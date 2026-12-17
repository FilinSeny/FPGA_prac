#include "../esp32_master_emulator/PacketLink.h"
#include <cassert>
#include <cstdio>
#include <vector>
using comm::PacketLink;

// Expected packet constants calculated independently from the SV concatenation.
int main() {
  static_assert(comm::makePacket(3, 1) == 0xD36, "node 2 to 3, data 1");
  static_assert(comm::makePacket(1, 3) == 0xD1E, "node 2 to 1, data 3");
  static_assert(!comm::validPacket(0xFFF), "reject FFF");
  static_assert(comm::validPacket(0xDBE), "DBE is valid; FFF must be rejected before normalization");
  static_assert(!comm::validPacket(0xE02), "reject third header bit");
  unsigned validCount=0;
  for(unsigned word=0;word<65536;++word) {
    bool expected = word<=0xFFF && (word>>9)==6 && ((word>>6)&1)==0 && (word&3)==2;
    assert(comm::validPacket(word)==expected);
    if(expected) ++validCount;
  }
  assert(validCount==64);
  for(unsigned src=0;src<4;++src) for(unsigned dst=0;dst<4;++dst) for(unsigned data=0;data<4;++data) {
    uint16_t word=comm::makePacket(dst,data,src);
    assert(comm::validPacket(word));
    assert(comm::source(word)==src && comm::destination(word)==dst && comm::payload(word)==data);
  }
  // 12 actual bits, MSB first, and precisely four idle bits between queued frames.
  PacketLink tx,rx;
  assert(tx.enqueue(0xD36)); assert(tx.enqueue(0xFFF)); assert(tx.enqueue(0xCB6));
  std::vector<unsigned> stream; std::vector<unsigned> received,finished;
  for(unsigned cycle=0;cycle<60;++cycle) {
    bool wire=tx.falling(); stream.push_back(wire);
    tx.rising(false); rx.rising(wire);
    PacketLink::Event e;
    while(rx.nextEvent(e)) if(e.kind==PacketLink::RX_FRAME) received.push_back(e.word);
    while(tx.nextEvent(e)) if(e.kind==PacketLink::TX_DONE) finished.push_back(e.word);
  }
  const char expectedFirst[]="110100110110";
  for(unsigned i=0;i<12;++i) assert(stream[i]==unsigned(expectedFirst[i]-'0'));
  for(unsigned i=12;i<16;++i) assert(stream[i]==0);
  assert((received==std::vector<unsigned>{0xD36,0xFFF,0xCB6}));
  assert(received==finished);
  assert(tx.txFinished==3 && !tx.busy() && tx.pending()==0);
  // Full duplex: independent simultaneous transmitters, no shared-data wire.
  PacketLink left,right;
  assert(left.enqueue(0xD1E)); assert(right.enqueue(0xCA6));
  std::vector<unsigned> leftRx,rightRx;
  for(unsigned c=0;c<24;++c) {
    bool a=left.falling(),b=right.falling(); left.rising(b); right.rising(a);
    PacketLink::Event e;
    while(left.nextEvent(e)) if(e.kind==PacketLink::RX_FRAME) leftRx.push_back(e.word);
    while(right.nextEvent(e)) if(e.kind==PacketLink::RX_FRAME) rightRx.push_back(e.word);
  }
  assert((leftRx==std::vector<unsigned>{0xCA6})); assert((rightRx==std::vector<unsigned>{0xD1E}));
  PacketLink bounded;
  for(unsigned i=0;i<PacketLink::TX_CAP;++i) assert(bounded.enqueue(0xD36));
  assert(!bounded.enqueue(0xD36));
  for(unsigned c=0;c<300;++c) { bounded.falling(); bounded.rising(false); }
  assert(bounded.txFinished==16 && bounded.droppedEvents==0); // 32 event slots exactly
  assert(bounded.enqueue(0xD36));
  for(unsigned c=0;c<20;++c) { bounded.falling(); bounded.rising(false); }
  assert(bounded.droppedEvents==2 && bounded.txFinished==17); // no clock/transport stall
  std::puts("PASS codec (65536 words), MSB-first framing, 4-bit gap, full duplex, queues/overflow");
}
