# Rails' file cache loses updates when requests increment a key at the same time, which would let
# a burst slip past a limit. A file lock keeps the count exact across threads and processes.
module LimitCounter
  LOCK_PATH = Rails.root.join("tmp", "limit_counter.lock")

  def self.increment(key, cache:, expires_in:)
    FileUtils.mkdir_p(LOCK_PATH.dirname)
    File.open(LOCK_PATH, File::RDWR | File::CREAT) do |lock|
      lock.flock(File::LOCK_EX)
      cache.increment(key, 1, expires_in: expires_in).to_i
    end
  end
end
