// SPDX-License-Identifier: BSD-2-Clause-Patent
// Runs the command slot pool of RootCommands.h under contention: no slot is held twice, none is lost,
// and no waiter sleeps forever. SlotPoolExtracted.h is cut from RootCommands.h by check_slot_pool.py.
#include <atomic>
#include <cassert>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <mutex>
#include <thread>
#include <vector>

struct UfsSlot { unsigned index; uint32_t bit; };
static constexpr unsigned kSlots = 32;
static UfsSlot ufsSlot (unsigned index) { return { index, 1U << index }; }
static thread_local unsigned tCpu = 0;
static unsigned cpu_number (void) { return tCpu; }
static void IODelay (unsigned) {}
static constexpr int THREAD_UNINT = 0;
struct IOLock { std::mutex mutex; std::map<const void *, std::condition_variable> events; };
static void IOLockLock (IOLock *lock) { lock->mutex.lock (); }
static void IOLockUnlock (IOLock *lock) { lock->mutex.unlock (); }
static bool IOLockTryLock (IOLock *lock) { return lock->mutex.try_lock (); }
static void IOLockSleep (IOLock *lock, const void *event, int)
{
  std::unique_lock<std::mutex> held (lock->mutex, std::adopt_lock);
  lock->events[event].wait (held);
  held.release ();
}
static void IOLockWakeup (IOLock *lock, const void *event, bool) { lock->events[event].notify_one (); }

#include "SlotPoolExtracted.h"

int main ()
{
  static IOLock lock;
  gSlotLock = &lock;
  for (const unsigned pool : { 1U, 3U, 31U }) {
    gSlotCount = pool + 1;
    const uint32_t all = pool == 32 ? ~0U : (1U << pool) - 1U;
    gSlotFree = all;
    std::atomic<uint32_t> held { 0 };
    std::atomic<uint64_t> done { 0 };
    std::vector<std::thread> threads;
    for (unsigned t = 0; t < 12; ++t) threads.emplace_back ([&, t] {
      tCpu = t;
      for (unsigned i = 0; i < 40000; ++i) {
        bool pooled = false;
        const UfsSlot slot = hostSlotTake (&pooled);
        if (!pooled || (held.fetch_or (slot.bit) & slot.bit)) { std::puts ("FAIL: slot held twice"); std::abort (); }
        if ((i & 63) == 0) std::this_thread::yield ();
        held.fetch_and (~slot.bit);
        hostSlotGive (slot, pooled);
        ++done;
      }
    });
    std::thread watchdog ([&] {
      uint64_t last = ~0ULL;
      for (;;) {
        const uint64_t now = done.load ();
        if (now == 12 * 40000) return;
        if (now == last) { std::puts ("FAIL: a waiter was never woken"); std::_Exit (1); }
        last = now;
        for (int i = 0; i < 50 && done.load () != 12 * 40000; ++i) std::this_thread::sleep_for (std::chrono::milliseconds (100));
      }
    });
    for (auto &thread : threads) thread.join ();
    watchdog.join ();
    if (gSlotFree != all || gSlotsBusy || gSlotWaitersNow || gSlotWaitHead || gSlotWaitTail) { std::puts ("FAIL: slot lost"); return 1; }
    std::printf ("PASS: %u slots, 12 threads, %llu waits\n", pool, static_cast<unsigned long long> (gSlotWaits));
  }
}
