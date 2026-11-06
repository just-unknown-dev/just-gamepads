#ifndef FLUTTER_PLUGIN_JUST_GAMEPADS_HANDLER_GATE_H_
#define FLUTTER_PLUGIN_JUST_GAMEPADS_HANDLER_GATE_H_

// Kept free of WinRT and Flutter so it can be unit tested on its own (see
// test/).

#include <mutex>

namespace just_gamepads {

// Lets callbacks that run on threads the plugin does not own reach an
// object only while the gate is open.
//
// Removing a WinRT event handler does not wait for a call already running
// on a WinRT thread, so a handler that captured its owner's `this` could
// run after the owner is gone. The handlers share a gate instead (through a
// shared_ptr, so it outlives the owner): Close() waits for a call inside to
// finish, and every later call returns without touching the target.
template <typename T>
class HandlerGate {
 public:
  explicit HandlerGate(T* target) : target_(target) {}

  HandlerGate(const HandlerGate&) = delete;
  HandlerGate& operator=(const HandlerGate&) = delete;

  // Calls `fn(target)` while the gate is open; returns whether it did. The
  // gate stays locked during the call, so `fn` must not wait for the thread
  // that closes it.
  template <typename Fn>
  bool Enter(Fn&& fn) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (target_ == nullptr) return false;
    fn(*target_);
    return true;
  }

  // Closes the gate for good: waits for a call inside, and later calls do
  // nothing.
  void Close() {
    std::lock_guard<std::mutex> lock(mutex_);
    target_ = nullptr;
  }

 private:
  std::mutex mutex_;
  T* target_;
};

}  // namespace just_gamepads

#endif  // FLUTTER_PLUGIN_JUST_GAMEPADS_HANDLER_GATE_H_
