#include "Arduino.h"
#include <cassert>
MockSerial Serial;
int pins[40]={}; hw_timer_t mockTimer; uint64_t alarmPeriod=0; void (*timerCallback)()=nullptr;
#include "../esp32_master_emulator/esp32_master_emulator.ino"

void command(const char *s) {Serial.input+=s;while(Serial.available())loop();}
void wireFrame(uint16_t word) {
 // Complete frame sampled on actual generated rising clock edges.
 for(int bit=11;bit>=0;--bit) {
   if(clockHigh) timerCallback(); // falling
   pins[PIN_LINK_RX]=(word>>bit)&1;
   timerCallback(); // rising
   loop();
 }
 for(int i=0;i<4;++i) {
   if(clockHigh) timerCallback();
   pins[PIN_LINK_RX]=0; timerCallback(); loop();
 }
}
int main() {
#if defined(CONFIG_IDF_TARGET_ESP32S3)
 static_assert(PIN_NET_CLK==4 && PIN_LINK_TX==5 && PIN_LINK_RX==6,"S3 GPIO mapping");
#else
 static_assert(PIN_NET_CLK==25 && PIN_LINK_TX==26 && PIN_LINK_RX==27,"classic GPIO mapping");
#endif
 setup();assert(timerCallback && alarmPeriod==100000);assert(!clockHigh);
 assert(pins[PIN_NET_CLK]==0 && pins[PIN_LINK_TX]==0);
 command("send 3 1\r\n");assert(packetLink.pending()==1);
 command("send 4 0\nraw 1000\nbits 110\nsend 1 4\n");assert(packetLink.pending()==1);
 command("send 2 3\n");assert(storedValid && storedPacket==0xD2E && packetLink.pending()==1);
 command("clear\n");assert(!storedValid);
 wireFrame(0xCB6); // source=1 dst=3: print but do not store on node 2
 assert(rxOther==1 && !storedValid);
 wireFrame(0xFFF);assert(rxBad==1 && !storedValid);
 wireFrame(0xCA6); // source=1 dst=2 data=1
 assert(rxGood==1 && storedValid && storedPacket==0xCA6);
 wireFrame(0xFFF);assert(rxBad==2 && storedPacket==0xCA6);
 command("echo on\n");wireFrame(0xCAA); // dst2, data2 -> echo D1A
 assert(rxGood==2 && storedPacket==0xCAA);
 command("raw FFF\nbits 110100110110\nstatus\n");
 assert(Serial.output.find("RX_DROP")!=std::string::npos);
 assert(Serial.output.find("ECHO_QUEUED")!=std::string::npos);
 assert(Serial.output.find("TX_DONE")!=std::string::npos);
 // Long lines are discarded as a whole; following command recovers.
 Serial.input=std::string(120,'x')+"\nhelp\n";
 while(Serial.available())loop();
 assert(Serial.output.find("line too long")!=std::string::npos);
 std::puts("PASS sketch with mocked Arduino API: timer, serial parser, local delivery, RX filtering/buffer, echo");
}
