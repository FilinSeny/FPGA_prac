#pragma once
#include <stdint.h>

namespace comm {
constexpr uint8_t SELF_ADDR = 2;
constexpr uint8_t FRAME_BITS = 12;
constexpr uint8_t GAP_BITS = 4;
constexpr uint16_t makePacket(uint8_t dst, uint8_t data, uint8_t src = SELF_ADDR) {
  return uint16_t(0xC02u | ((src & 3u) << 7) | ((dst & 3u) << 4) | ((data & 3u) << 2));
}
constexpr bool validPacket(uint16_t word) {
  return (word & 0xFE43u) == 0xC02u;
}
constexpr uint8_t source(uint16_t word) { return (word >> 7) & 3u; }
constexpr uint8_t destination(uint16_t word) { return (word >> 4) & 3u; }
constexpr uint8_t payload(uint16_t word) { return (word >> 2) & 3u; }

// Methods reached from ISR are forced inline; no allocation or Serial in ISR.
#define LINK_INLINE inline __attribute__((always_inline))
class PacketLink {
 public:
  enum Kind : uint8_t { TX_START, TX_DONE, RX_FRAME };
  struct Event { uint32_t cycle; uint16_t word; Kind kind; };
  static constexpr uint8_t TX_CAP = 16, EVENT_CAP = 32;

  LINK_INLINE bool enqueue(uint16_t word) {
    if (txCount_ == TX_CAP) return false;
    txQueue_[txWrite_] = word & 0xFFFu;
    txWrite_ = (txWrite_ + 1u) & (TX_CAP - 1u);
    ++txCount_;
    return true;
  }
  LINK_INLINE bool nextEvent(Event &event) {
    if (!eventCount_) return false;
    event = events_[eventRead_];
    eventRead_ = (eventRead_ + 1u) & (EVENT_CAP - 1u);
    --eventCount_;
    return true;
  }
  // Called at falling clock edge; returned bit stays stable through next rising.
  LINK_INLINE bool falling() {
    if (gap_) { --gap_; return false; }
    if (!txActive_) {
      if (!txCount_) return false;
      txWord_ = txQueue_[txRead_];
      txRead_ = (txRead_ + 1u) & (TX_CAP - 1u);
      --txCount_;
      txActive_ = true;
      txLeft_ = FRAME_BITS;
      ++txStarted;
      push(TX_START, txWord_);
    }
    --txLeft_;
    return (txWord_ >> txLeft_) & 1u;
  }
  // Same start detection as receiver.sv: 11, then ten bits, then one hold cycle.
  LINK_INLINE void rising(bool input) {
    ++cycles;
    switch (rxState_) {
      case 0: if (input) rxState_ = 1; break;
      case 1:
        if (input) { rxWord_ = 3; rxLeft_ = FRAME_BITS - 2; rxState_ = 2; }
        else rxState_ = 0;
        break;
      case 2:
        rxWord_ = ((rxWord_ << 1) | uint16_t(input)) & 0xFFFu;
        if (--rxLeft_ == 0) { ++rxFrames; push(RX_FRAME, rxWord_); rxState_ = 3; }
        break;
      default: rxState_ = 0; break;
    }
    if (txActive_ && txLeft_ == 0) {
      txActive_ = false;
      gap_ = GAP_BITS;
      ++txFinished;
      push(TX_DONE, txWord_);
    }
  }
  LINK_INLINE uint8_t pending() const { return txCount_; }
  LINK_INLINE bool busy() const { return txActive_; }
  uint32_t cycles = 0, txStarted = 0, txFinished = 0, rxFrames = 0, droppedEvents = 0;

 private:
  LINK_INLINE void push(Kind kind, uint16_t word) {
    if (eventCount_ == EVENT_CAP) { ++droppedEvents; return; }
    events_[eventWrite_] = Event{cycles, word, kind};
    eventWrite_ = (eventWrite_ + 1u) & (EVENT_CAP - 1u);
    ++eventCount_;
  }
  uint16_t txQueue_[TX_CAP] = {};
  Event events_[EVENT_CAP] = {};
  uint8_t txRead_ = 0, txWrite_ = 0, txCount_ = 0;
  uint8_t eventRead_ = 0, eventWrite_ = 0, eventCount_ = 0;
  uint16_t txWord_ = 0, rxWord_ = 0;
  uint8_t txLeft_ = 0, rxLeft_ = 0, rxState_ = 0, gap_ = 0;
  bool txActive_ = false;
};
#undef LINK_INLINE
}  // namespace comm
