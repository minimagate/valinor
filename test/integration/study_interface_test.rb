require "test_helper"

class StudyInterfaceTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @course = create_course
    @block = @course.blocks.first
  end

  test "course list, outline and block pages render" do
    get root_path
    assert_response :success
    assert_select "a", text: /Aritmetica/

    get course_path(@course.slug)
    assert_response :success
    assert_select "h1", text: "Aritmetica"
    assert_select "a[href=?]", block_path(@block.uid)

    get block_path(@block.uid)
    assert_response :success
    assert_select ".prose", text: /Statement of Subgroups/
  end

  test "an unknown course or block is a 404, not a crash" do
    get course_path("nope")
    assert_response :not_found
    get block_path("blk_nope")
    assert_response :not_found
  end

  test "marking a block learned and unlearned" do
    post block_learned_path(@block.uid)
    assert_redirected_to block_path(@block.uid)
    assert @block.reload.learned?
    delete block_learned_path(@block.uid)
    assert_not @block.reload.learned?
  end

  test "math is passed to the browser as escaped data, not as markup" do
    @block.update!(content: "Let $x < y$ and <script>alert(1)</script>.")
    get block_path(@block.uid)
    assert_select "script", text: /alert/, count: 0
    assert_select ".math[data-tex=?]", "x < y"
  end

  test "starting a conversation stores the message and enqueues the tutor" do
    assert_enqueued_with(job: TutorTurnJob) do
      post conversations_path, params: { course: @course.slug, content: "Why is the identity in every subgroup?" }
    end
    conversation = Conversation.last
    assert_redirected_to conversation_path(conversation)
    assert_equal %w[user assistant], conversation.messages.order(:id).map(&:role)
    follow_redirect!
    assert_response :success
    assert_select ".message.user", text: /identity in every subgroup/
  end

  test "a conversation started from a block belongs to that block" do
    post conversations_path, params: { block: @block.uid, content: "Explain." }
    conversation = Conversation.last
    assert_equal @block, conversation.block
    assert_redirected_to conversation_path(conversation)
    follow_redirect!
    assert_response :success
    assert_select "nav.tabs a[aria-current=page]", text: "Chat"
    assert_select ".crumbs a[href=?]", block_path(@block)
  end

  test "the block page has no chat, only a link that opens the Chat tab in a new tab with a starter prompt" do
    get block_path(@block.uid)
    assert_select "#messages", count: 0
    assert_select ".composer", count: 0
    link = css_select(".ask a[target=_blank][rel=noopener]").first
    assert link
    uri = URI.parse(link["href"])
    assert_equal new_conversation_path, uri.path
    params = Rack::Utils.parse_query(uri.query)
    assert_equal @block.uid, params["block"]
    assert_includes params["prompt"], @block.title
  end

  test "the new conversation page prefills the composer from the prompt, escaped and capped" do
    get new_conversation_path(block: @block.uid, prompt: "<b>Why</b> #{'x' * 400}")
    assert_response :success
    assert_select "input[name=block][value=?]", @block.uid
    textarea = css_select("textarea[name=content]").first
    assert_equal ConversationsController::PROMPT_LIMIT, textarea.text.strip.length
    assert textarea.text.strip.start_with?("<b>Why</b>")
    assert_no_match(/<b>Why/, response.body)

    get new_conversation_path(course: @course.slug, prompt: "   ")
    assert_select ".empty", text: "No conversations yet."
    assert_equal "", css_select("textarea[name=content]").first.text.strip
  end

  test "block conversations live in the Chat tab and old block links redirect there" do
    conversation = @course.conversations.create!(block: @block)
    Message.send_to_tutor!(conversation, "What does this block say?")
    get conversation_path(conversation.uid)
    assert_response :success
    assert_select ".crumbs a[href=?]", block_path(@block)

    get new_conversation_path(course: @course.slug)
    assert_select ".convos a[href=?]", conversation_path(conversation)

    get block_path(@block.uid, c: conversation.uid)
    assert_redirected_to conversation_path(conversation)

    get block_path(@block.uid)
    assert_select ".ask .convos a[href=?][target=_blank]", conversation_path(conversation)
  end

  test "empty messages are ignored and a busy conversation refuses a second message" do
    assert_no_enqueued_jobs { post conversations_path, params: { course: @course.slug, content: "  " } }

    conversation = @course.conversations.create!
    Message.send_to_tutor!(conversation, "First")
    clear_enqueued_jobs
    post conversation_messages_path(conversation.uid), params: { content: "Second" }
    assert_response :unprocessable_entity
    assert_no_enqueued_jobs
  end

  test "stop marks only a streaming message and never changes a finished one" do
    conversation = @course.conversations.create!
    _user, assistant = Message.send_to_tutor!(conversation, "Hi")
    post stop_message_path(assistant)
    assert_equal "stopped", assistant.reload.status

    assistant.update!(status: "complete")
    post stop_message_path(assistant)
    assert_equal "complete", assistant.reload.status
  end

  test "a streaming message older than two minutes is shown as interrupted" do
    conversation = @course.conversations.create!
    _user, assistant = Message.send_to_tutor!(conversation, "Hi")
    assistant.update_columns(updated_at: 5.minutes.ago)
    get conversation_path(conversation.uid)
    assert_equal "failed", assistant.reload.status
  end

  test "sync returns the current messages and composer so a page that missed live updates catches up" do
    conversation = @course.conversations.create!
    _user, assistant = Message.send_to_tutor!(conversation, "Hi")
    assistant.update_columns(status: "complete", content: "Here is the answer.")

    get sync_conversation_path(conversation.uid), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, "Here is the answer."
    assert_includes response.body, %(target="messages")
    assert_includes response.body, %(target="#{ActionView::RecordIdentifier.dom_id(conversation, :composer)}")
    assert_no_match(/class="stop"/, response.body)
  end

  test "the memory page is read-only and renders empty memory" do
    get memory_path
    assert_response :success
    assert_select "form", count: 0
  end

  test "pages never contain the api key" do
    ENV["OPENROUTER_API_KEY"] = "sk-or-test-SECRET-123"
    [ root_path, course_path(@course.slug), block_path(@block.uid), memory_path ].each do |path|
      get path
      assert_not_includes response.body, "sk-or-test-SECRET-123"
    end
  ensure
    ENV.delete("OPENROUTER_API_KEY")
  end
end
