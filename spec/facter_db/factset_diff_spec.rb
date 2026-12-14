# frozen_string_literal: true

require 'spec_helper'
require 'facterdb/factset_diff'

describe FacterDB::FactsetDiff do
  describe '.flatten' do
    it 'flattens nested hashes and arrays into path segments' do
      facts = { 'os' => { 'name' => 'Debian', 'release' => { 'major' => '12' } }, 'list' => %w[a b], 'empty' => {} }
      expect(described_class.flatten(facts)).to eq(
        %w[os name] => 'Debian',
        %w[os release major] => '12',
        %w[list 0] => 'a',
        %w[list 1] => 'b',
        %w[empty] => {},
      )
    end

    it 'keeps dots in keys inside one segment' do
      expect(described_class.flatten('mountpoints' => { '/mnt/a.b' => { 'used' => '1' } }).keys).to eq([['mountpoints', '/mnt/a.b', 'used']])
    end
  end

  describe '.volatile?' do
    it { expect(described_class).to be_volatile(%w[uptime]) }
    it { expect(described_class).to be_volatile(%w[load_averages 1m]) }
    it { expect(described_class).to be_volatile(%w[mountpoints /boot used_bytes]) }
    it { expect(described_class).to be_volatile(%w[ssh rsa fingerprints sha256]) }
    it { expect(described_class).to be_volatile(%w[sshrsakey]) }
    it { expect(described_class).not_to be_volatile(%w[mountpoints /boot device]) }
    it { expect(described_class).not_to be_volatile(%w[uptime_days]) }
    it { expect(described_class).not_to be_volatile(%w[os name]) }
  end

  describe '.diff' do
    subject(:diff) { described_class.diff(old_facts, new_facts) }

    let(:old_facts) { { 'os' => { 'name' => 'Debian' }, 'uptime' => '1 day', 'load_averages' => { '1m' => 0.1 }, 'gone' => 'x' } }
    let(:new_facts) { { 'os' => { 'name' => 'Ubuntu' }, 'uptime' => '2 days', 'new' => 'y' } }

    it 'reports added facts' do
      expect(diff[:added]).to eq([%w[new]])
    end

    it 'reports removed facts, including volatile ones' do
      expect(diff[:removed]).to contain_exactly(%w[gone], %w[load_averages 1m])
    end

    it 'reports changed values of non-volatile facts only' do
      expect(diff[:changed]).to eq(%w[os name] => %w[Debian Ubuntu])
    end
  end

  describe '.previous_factset' do
    it 'finds the same factset from the closest older facter version' do
      expect(described_class.previous_factset('facts/5.6/debian-12-x86_64.facts')).to eq('facts/5.4/debian-12-x86_64.facts')
    end

    it 'compares facter versions numerically' do
      expect(described_class.previous_factset('facts/5.1/redhat-9-x86_64.facts')).to eq('facts/4.11/redhat-9-x86_64.facts')
    end

    it 'returns nil without an older factset' do
      expect(described_class.previous_factset('facts/4.0/does-not-exist.facts')).to be_nil
    end
  end
end
