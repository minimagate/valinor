"""Restricted calculator for the Valinor tutor.

Reads one JSON request on stdin, writes one JSON response on stdout.

Model-supplied text is never passed to eval directly: every expression is
first checked against a whitelist of tokens (numbers, operators, declared
single-letter variables and a fixed set of function names) and is then parsed
with a minimal global namespace. Operations are a closed set; there is no way
to run arbitrary Python.
"""
import json
import re
import resource
import sys

CPU_SECONDS = 5
MEMORY_BYTES = 1024 * 1024 * 1024
MAX_EXPRESSION = 400
MAX_RESULT = 4000
MAX_INTEGER_DIGITS = 400
MAX_FACTOR_DIGITS = 30
MAX_MATRIX = 8


class CalculatorError(Exception):
    pass


def limit_resources():
    resource.setrlimit(resource.RLIMIT_CPU, (CPU_SECONDS, CPU_SECONDS))
    try:
        resource.setrlimit(resource.RLIMIT_AS, (MEMORY_BYTES, MEMORY_BYTES))
    except (ValueError, OSError):
        pass  # not enforceable on every platform; the CPU limit and timeout still apply


limit_resources()

import sympy as sp  # noqa: E402
from sympy.parsing.sympy_parser import (  # noqa: E402
    convert_xor, implicit_multiplication, parse_expr, standard_transformations)

FUNCTIONS = {
    "sqrt": sp.sqrt, "exp": sp.exp, "log": sp.log, "ln": sp.log, "sin": sp.sin, "cos": sp.cos,
    "tan": sp.tan, "asin": sp.asin, "acos": sp.acos, "atan": sp.atan, "sinh": sp.sinh, "cosh": sp.cosh,
    "tanh": sp.tanh, "abs": sp.Abs, "factorial": sp.factorial, "binomial": sp.binomial,
    "floor": sp.floor, "ceiling": sp.ceiling, "gcd": sp.gcd, "lcm": sp.lcm, "Rational": sp.Rational,
}
CONSTANTS = {"pi": sp.pi, "e": sp.E, "E": sp.E, "I": sp.I, "oo": sp.oo}
GLOBALS = {"__builtins__": {}, "Integer": sp.Integer, "Float": sp.Float, "Rational": sp.Rational, "Symbol": sp.Symbol}
TOKEN = re.compile(r"\s*(?:(\d+\.?\d*)|([A-Za-z][A-Za-z0-9]*)|(\*\*|[-+*/^(),]))")
TRANSFORMATIONS = standard_transformations + (convert_xor, implicit_multiplication)


def check_tokens(text, variables):
    if not isinstance(text, str) or not text.strip():
        raise CalculatorError("expression must be a non-empty string")
    if len(text) > MAX_EXPRESSION:
        raise CalculatorError(f"expression is longer than {MAX_EXPRESSION} characters")
    position = 0
    while position < len(text):
        if text[position:].strip() == "":
            break
        match = TOKEN.match(text, position)
        if not match:
            raise CalculatorError(f"unsupported character near {text[position:position + 10]!r}")
        number, name = match.group(1), match.group(2)
        if number and len(number) > MAX_INTEGER_DIGITS:
            raise CalculatorError("number is too large")
        if name and name not in FUNCTIONS and name not in CONSTANTS and name not in variables:
            raise CalculatorError(f"unknown name {name!r}; variables must be single letters or declared")
        position = match.end()


def declared_variables(request):
    names = request.get("variables") or ([request["variable"]] if request.get("variable") else [])
    for name in names:
        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z]", name):
            raise CalculatorError("variables must be single letters")
    return names


def parse(text, variables):
    # Single-letter names not declared are still allowed as free symbols.
    free = set(re.findall(r"(?<![A-Za-z])[A-Za-z](?![A-Za-z0-9])", text)) | set(variables)
    allowed = {name for name in free if name not in CONSTANTS and name not in FUNCTIONS}
    check_tokens(text, allowed)
    local = {**FUNCTIONS, **CONSTANTS, **{name: sp.Symbol(name) for name in allowed}}
    return parse_expr(text, local_dict=local, global_dict=dict(GLOBALS), transformations=TRANSFORMATIONS)


def equation(text, variables):
    if "=" in text:
        left, _, right = text.partition("=")
        return sp.Eq(parse(left, variables), parse(right, variables))
    return parse(text, variables)


def integer(value, name="value", digits=MAX_INTEGER_DIGITS):
    if isinstance(value, bool) or not isinstance(value, int):
        raise CalculatorError(f"{name} must be an integer")
    if len(str(abs(value))) > digits:
        raise CalculatorError(f"{name} has more than {digits} digits")
    return value


def matrix(rows, name="matrix"):
    if not isinstance(rows, list) or not rows or not all(isinstance(row, list) and row for row in rows):
        raise CalculatorError(f"{name} must be a non-empty list of rows")
    if len(rows) > MAX_MATRIX or any(len(row) > MAX_MATRIX for row in rows):
        raise CalculatorError(f"{name} is larger than {MAX_MATRIX}x{MAX_MATRIX}")
    if len({len(row) for row in rows}) != 1:
        raise CalculatorError(f"{name} rows must have equal length")
    return sp.Matrix([[parse(str(cell), []) for cell in row] for row in rows])


def need(request, key):
    if request.get(key) is None:
        raise CalculatorError(f"{request['operation']} needs {key!r}")
    return request[key]


def op_evaluate(r):
    return parse(need(r, "expression"), declared_variables(r)).doit()


def op_simplify(r):
    return sp.simplify(parse(need(r, "expression"), declared_variables(r)))


def op_expand(r):
    return sp.expand(parse(need(r, "expression"), declared_variables(r)))


def op_factor(r):
    return sp.factor(parse(need(r, "expression"), declared_variables(r)))


def op_factorint(r):
    n = integer(need(r, "value"), digits=MAX_FACTOR_DIGITS)
    factors = sp.factorint(n)
    return " * ".join(f"{p}^{e}" if e > 1 else str(p) for p, e in sorted(factors.items())) or "1"


def op_gcd(r):
    return sp.igcd(*[integer(v) for v in need(r, "values")])


def op_lcm(r):
    return sp.ilcm(*[integer(v) for v in need(r, "values")])


def op_mod(r):
    modulus = integer(need(r, "modulus"), "modulus")
    if modulus == 0:
        raise CalculatorError("modulus must not be zero")
    return integer(need(r, "value")) % modulus


def op_mod_pow(r):
    modulus = integer(need(r, "modulus"), "modulus")
    if modulus <= 0:
        raise CalculatorError("modulus must be positive")
    return pow(integer(need(r, "base"), "base"), integer(need(r, "exponent"), "exponent"), modulus)


def op_mod_inverse(r):
    modulus = integer(need(r, "modulus"), "modulus")
    if modulus <= 1:
        raise CalculatorError("modulus must be greater than 1")
    try:
        return pow(integer(need(r, "value")), -1, modulus)
    except ValueError:
        raise CalculatorError("the value has no inverse modulo that modulus (not coprime)")


def op_solve(r):
    variables = declared_variables(r)
    equations = [equation(text, variables) for text in need(r, "equations")]
    symbols = [sp.Symbol(name) for name in variables] or sorted(set().union(*[e.free_symbols for e in equations]), key=str)
    return sp.solve(equations, symbols, dict=True)


def op_diff(r):
    variables = declared_variables(r)
    order = integer(r.get("order", 1), "order", digits=2)
    return sp.diff(parse(need(r, "expression"), variables), sp.Symbol(need(r, "variable")), order)


def op_integrate(r):
    variables = declared_variables(r)
    expression = parse(need(r, "expression"), variables)
    symbol = sp.Symbol(need(r, "variable"))
    if r.get("lower") is not None and r.get("upper") is not None:
        return sp.integrate(expression, (symbol, parse(str(r["lower"]), []), parse(str(r["upper"]), [])))
    return sp.integrate(expression, symbol)


def op_matrix_det(r):
    return matrix(need(r, "matrix")).det()


def op_matrix_inverse(r):
    try:
        return matrix(need(r, "matrix")).inv()
    except (sp.matrices.exceptions.NonInvertibleMatrixError, sp.matrices.exceptions.NonSquareMatrixError, ValueError):
        raise CalculatorError("the matrix is not invertible")


def op_matrix_rank(r):
    return matrix(need(r, "matrix")).rank()


def op_matrix_transpose(r):
    return matrix(need(r, "matrix")).T


def op_matrix_rref(r):
    return matrix(need(r, "matrix")).rref()[0]


def op_matrix_eigenvalues(r):
    return matrix(need(r, "matrix")).eigenvals()


def op_matrix_multiply(r):
    try:
        return matrix(need(r, "matrix")) * matrix(need(r, "matrix_b"), "matrix_b")
    except sp.matrices.exceptions.ShapeError:
        raise CalculatorError("the matrices have incompatible shapes")


def op_matrix_add(r):
    try:
        return matrix(need(r, "matrix")) + matrix(need(r, "matrix_b"), "matrix_b")
    except sp.matrices.exceptions.ShapeError:
        raise CalculatorError("the matrices have incompatible shapes")


OPERATIONS = {name[3:]: function for name, function in globals().items() if name.startswith("op_")}


def render(value):
    text = value if isinstance(value, str) else str(value)
    if len(text) > MAX_RESULT:
        raise CalculatorError("the result is too long to display")
    response = {"ok": True, "result": text}
    if not isinstance(value, str):
        try:
            response["latex"] = sp.latex(value)
        except Exception:
            pass
        try:
            if getattr(value, "is_number", False) and not value.is_Integer:
                response["approximate"] = str(sp.N(value, 15))
        except Exception:
            pass
    return response


def main():
    if sys.argv[1:] == ["--operations"]:
        print(json.dumps(sorted(OPERATIONS)))
        return
    try:
        request = json.loads(sys.stdin.read())
        if not isinstance(request, dict) or request.get("operation") not in OPERATIONS:
            raise CalculatorError(f"unknown operation; choose one of: {', '.join(sorted(OPERATIONS))}")
        response = render(OPERATIONS[request["operation"]](request))
    except CalculatorError as error:
        response = {"ok": False, "error": str(error)}
    except (sp.SympifyError, SyntaxError, TypeError, ValueError, ZeroDivisionError, sp.PolynomialError, NotImplementedError) as error:
        response = {"ok": False, "error": f"could not compute: {type(error).__name__}: {str(error)[:200]}"}
    except RecursionError:
        response = {"ok": False, "error": "the expression is too deeply nested"}
    json.dump(response, sys.stdout)


main()
