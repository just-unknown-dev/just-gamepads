#include "handler_gate.h"

#include <gtest/gtest.h>

#include <atomic>
#include <chrono>
#include <thread>

namespace just_gamepads {
namespace test {

struct Counter {
  int calls = 0;
};

TEST(HandlerGate, CallsTheTargetWhileOpen) {
  Counter counter;
  HandlerGate<Counter> gate(&counter);

  EXPECT_TRUE(gate.Enter([](Counter& c) { c.calls++; }));
  EXPECT_TRUE(gate.Enter([](Counter& c) { c.calls++; }));

  EXPECT_EQ(counter.calls, 2);
}

TEST(HandlerGate, TurnsLaterCallsAwayOnceClosed) {
  Counter counter;
  HandlerGate<Counter> gate(&counter);

  gate.Close();

  EXPECT_FALSE(gate.Enter([](Counter& c) { c.calls++; }));
  EXPECT_EQ(counter.calls, 0);
}

TEST(HandlerGate, CloseWaitsForACallAlreadyInside) {
  // A WinRT handler that is mid-call when Stop() runs: Close() must not
  // return until it is done, or the watcher could be destroyed under it.
  Counter counter;
  HandlerGate<Counter> gate(&counter);
  std::atomic<bool> inside{false};
  std::atomic<bool> release{false};
  std::atomic<bool> closed{false};

  std::thread handler([&] {
    gate.Enter([&](Counter& c) {
      inside = true;
      while (!release) std::this_thread::yield();
      c.calls++;
    });
  });
  while (!inside) std::this_thread::yield();
  std::thread closer([&] {
    gate.Close();
    closed = true;
  });

  // Close() is blocked for as long as the call is inside; a wrong gate lets
  // it through at once.
  std::this_thread::sleep_for(std::chrono::milliseconds(50));
  EXPECT_FALSE(closed.load());

  release = true;
  handler.join();
  closer.join();
  EXPECT_TRUE(closed.load());
  EXPECT_EQ(counter.calls, 1);
  EXPECT_FALSE(gate.Enter([](Counter& c) { c.calls++; }));
}

}  // namespace test
}  // namespace just_gamepads
