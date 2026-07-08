# frozen_string_literal: true

require 'json'
require 'stringio'

RSpec.describe Kaisoku::Evaluator::CLI do
  it 'prints simple ratios' do
    output = capture_stdout do
      expect(described_class.new(['--total', '10', '--selected', '4']).call).to eq(0)
    end

    expect(output).to include('Selection ratio: 40.00%')
  end

  it 'writes JSON and history for simple eval ratios' do
    path = File.join(@root, 'eval.json')
    history = File.join(@root, 'history.jsonl')

    capture_stdout do
      expect(described_class.new(['--total', '10', '--selected', '4', '--json-report', path, '--history',
                                  history]).call).to eq(0)
    end
    payload = JSON.parse(File.read(path))
    record = JSON.parse(File.read(history).lines.last)

    expect(payload['selection_ratio']).to eq(0.4)
    expect(record['recorded_at']).to be_a(Integer)
  end

  it 'returns usage errors when required ratio args are missing' do
    capture_stderr do
      expect(described_class.new([]).call).to eq(1)
    end
  end

  def capture_stdout
    original = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = original
  end

  def capture_stderr
    original = $stderr
    $stderr = StringIO.new
    yield
    $stderr.string
  ensure
    $stderr = original
  end
end
