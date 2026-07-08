# frozen_string_literal: true

RSpec.describe 'inline snapshots' do
  it 'rewrites inline snapshot matcher arguments' do
    line = "expect(value).to match_inline_snapshot(\"old\")\n"

    expect(Kaisoku::Snapshot::Inline.replace_argument(line, '"new"')).to eq(
      "expect(value).to match_inline_snapshot(\"new\")\n"
    )
  end

  it 'rewrites heredoc inline snapshots' do
    lines = [
      "expect(value).to match_inline_snapshot(<<~SNAPSHOT)\n",
      "  old\n",
      "SNAPSHOT\n"
    ]

    Kaisoku::Snapshot::Inline.replace_in_lines(lines, 0, "new\nvalue")

    expect(lines).to eq([
                          "expect(value).to match_inline_snapshot(<<~SNAPSHOT)\n",
                          "  new\n",
                          "  value\n",
                          "SNAPSHOT\n"
                        ])
  end

  it 'ignores lines without matcher arguments' do
    expect(Kaisoku::Snapshot::Inline.replace_argument("expect(value).to eq(1)\n",
                                                      '"new"')).to eq("expect(value).to eq(1)\n")
  end
end
