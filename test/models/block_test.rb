require "test_helper"

class BlockTest < ActiveSupport::TestCase
  setup { @block = create_course.blocks.first }

  test "learning is explicit and reversible" do
    assert_not @block.learned?
    @block.learn!
    assert @block.learned?
    @block.unlearn!
    assert_not @block.learned?
    assert_nil @block.learned_at
  end

  test "a material edit after learning is surfaced" do
    @block.learn!
    assert_not @block.changed_since_learned?
    @block.update!(content: "A different statement.")
    assert @block.changed_since_learned?
  end

  test "reformatting whitespace is not a material edit" do
    @block.update!(content: "Statement   of\nSubgroups.")
    @block.learn!
    @block.update!(content: "Statement of Subgroups.")
    assert_not @block.changed_since_learned?
  end

  test "uids are prefixed and stable across edits" do
    uid = @block.uid
    @block.update!(title: "Renamed")
    assert_match(/\Ablk_[a-z0-9]{10}\z/, uid)
    assert_equal uid, @block.reload.uid
  end

  test "deleting a block keeps its conversations and remembers the title" do
    conversation = Conversation.create!(course: @block.course, block: @block)
    @block.destroy!
    assert conversation.reload.block_removed?
  end
end
