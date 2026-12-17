#include <Arduino.h>
#include <esp_arduino_version.h>
#include <stdlib.h>
#include <string.h>
#include "PacketLink.h"

// GPIO numbers, not header positions. S3 avoids native USB GPIO19/20.
#if defined(CONFIG_IDF_TARGET_ESP32S3)
constexpr uint8_t PIN_NET_CLK = 4;
constexpr uint8_t PIN_LINK_TX = 5;  // ESP32-S3 -> FPGA DATA_IN[0]
constexpr uint8_t PIN_LINK_RX = 6;  // FPGA DATA_OUT[0] -> ESP32-S3
#elif defined(CONFIG_IDF_TARGET_ESP32)
constexpr uint8_t PIN_NET_CLK = 25;
constexpr uint8_t PIN_LINK_TX = 26;
constexpr uint8_t PIN_LINK_RX = 27;
#else
#error "Select ESP32S3 Dev Module or ESP32 Dev Module; C3 and other GPIO maps are not configured."
#endif
constexpr uint32_t CLOCK_HZ = 5;
constexpr uint32_t HALF_PERIOD_US = 1000000u / (2u * CLOCK_HZ);
static_assert(CLOCK_HZ > 0 && 1000000u % (2u * CLOCK_HZ) == 0, "Use exact integer period");

comm::PacketLink packetLink;
portMUX_TYPE linkMux = portMUX_INITIALIZER_UNLOCKED;
hw_timer_t *netTimer = nullptr;
bool clockHigh = false;  // touched only in timer ISR after setup
bool autoEcho = false;
bool storedValid = false;
uint16_t storedPacket = 0;
uint32_t rxGood = 0, rxBad = 0, rxOther = 0, echoDropped = 0;

void ARDUINO_ISR_ATTR onHalfPeriod() {
  portENTER_CRITICAL_ISR(&linkMux);
  if (clockHigh) {
    digitalWrite(PIN_NET_CLK, LOW);
    digitalWrite(PIN_LINK_TX, packetLink.falling() ? HIGH : LOW);
    clockHigh = false;
  } else {
    digitalWrite(PIN_NET_CLK, HIGH);
    packetLink.rising(digitalRead(PIN_LINK_RX) != LOW);
    clockHigh = true;
  }
  portEXIT_CRITICAL_ISR(&linkMux);
}

bool queuePacket(uint16_t word) {
  portENTER_CRITICAL(&linkMux);
  bool ok = packetLink.enqueue(word);
  portEXIT_CRITICAL(&linkMux);
  return ok;
}

void printPacket(const char *label, uint16_t word, uint32_t cycle) {
  char bits[13];
  for (uint8_t i = 0; i < 12; ++i) bits[i] = ((word >> (11 - i)) & 1u) ? '1' : '0';
  bits[12] = 0;
  Serial.printf("%s cycle=%lu hex=%03X bits=%s src=%u dst=%u data=%u header=%s\n",
                label, (unsigned long)cycle, (unsigned)word, bits,
                (unsigned)comm::source(word), (unsigned)comm::destination(word),
                (unsigned)comm::payload(word), comm::validPacket(word) ? "OK" : "BAD");
}

void showHelp() {
  Serial.println("ESP32 node 2, master clock 5 Hz, synchronous 12-bit packetLink.");
  Serial.println("send DST DATA : decimal fields 0..3, source=2; e.g. send 3 1");
  Serial.println("raw HEX       : transmit exact 12 bits; e.g. raw FFF");
  Serial.println("bits BINARY   : transmit exactly 12 bits; e.g. bits 110100110110");
  Serial.println("echo on/off   : reply to valid packets addressed to 2; default off");
  Serial.println("status        : counters and last locally stored packet");
  Serial.println("clear         : clear local stored packet; clock keeps running");
  Serial.println("help          : commands; Serial=115200, line ending=Newline");
  Serial.println("TX_DONE means bits sent, not FPGA acknowledgement.");
}

void showStatus() {
  uint32_t cycles, started, finished, received, dropped;
  uint8_t pending; bool busy;
  portENTER_CRITICAL(&linkMux);
  cycles = packetLink.cycles; started = packetLink.txStarted; finished = packetLink.txFinished;
  received = packetLink.rxFrames; dropped = packetLink.droppedEvents;
  pending = packetLink.pending(); busy = packetLink.busy();
  portEXIT_CRITICAL(&linkMux);
  Serial.printf("addr=2 clock=%luHz cycles=%lu queue=%u/%u busy=%u echo=%s\n",
                (unsigned long)CLOCK_HZ, (unsigned long)cycles, (unsigned)pending,
                (unsigned)comm::PacketLink::TX_CAP, (unsigned)busy, autoEcho ? "on" : "off");
  Serial.printf("tx_start=%lu tx_done=%lu rx_frames=%lu good=%lu bad=%lu other=%lu event_drop=%lu echo_drop=%lu\n",
                (unsigned long)started, (unsigned long)finished, (unsigned long)received,
                (unsigned long)rxGood, (unsigned long)rxBad, (unsigned long)rxOther,
                (unsigned long)dropped, (unsigned long)echoDropped);
  if (storedValid) printPacket("BUFFER", storedPacket, cycles);
  else Serial.println("BUFFER empty");
}

bool parseNumber(const char *s, unsigned base, unsigned maximum, uint16_t &out) {
  if (!s || !*s || *s == '-') return false;
  char *end;
  unsigned long value = strtoul(s, &end, base);
  if (*end || value > maximum) return false;
  out = uint16_t(value);
  return true;
}

void handleLine(char *line) {
  char *save = nullptr, *arg[4] = {};
  unsigned n = 0;
  for (char *p = strtok_r(line, " \t", &save); p; p = strtok_r(nullptr, " \t", &save)) {
    if (n == 4) { Serial.println("ERR too many arguments"); return; }
    arg[n++] = p;
  }
  if (!n) return;
  uint16_t word = 0, dst = 0, data = 0;
  bool transmit = false;
  if (n == 1 && !strcmp(arg[0], "help")) { showHelp(); return; }
  if (n == 1 && !strcmp(arg[0], "status")) { showStatus(); return; }
  if (n == 1 && !strcmp(arg[0], "clear")) {
    storedValid = false; storedPacket = 0; Serial.println("BUFFER cleared; clock running"); return;
  }
  if (n == 2 && !strcmp(arg[0], "echo") && (!strcmp(arg[1], "on") || !strcmp(arg[1], "off"))) {
    autoEcho = !strcmp(arg[1], "on"); Serial.printf("echo=%s\n", autoEcho ? "on" : "off"); return;
  }
  if (n == 3 && !strcmp(arg[0], "send")) {
    if (!parseNumber(arg[1], 10, 3, dst) || !parseNumber(arg[2], 10, 3, data)) {
      Serial.println("ERR DST and DATA must be decimal 0..3"); return;
    }
    word = comm::makePacket(dst, data);
    if (dst == comm::SELF_ADDR) {
      storedPacket = word; storedValid = true;
      printPacket("LOCAL (not on wire)", word, 0); return;
    }
    transmit = true;
  } else if (n == 2 && !strcmp(arg[0], "raw")) {
    if (!parseNumber(arg[1], 16, 0xFFF, word)) { Serial.println("ERR raw expects 000..FFF"); return; }
    transmit = true;
  } else if (n == 2 && !strcmp(arg[0], "bits")) {
    if (strlen(arg[1]) != 12) { Serial.println("ERR bits expects exactly 12 binary digits"); return; }
    for (unsigned i = 0; i < 12; ++i) {
      if (arg[1][i] != '0' && arg[1][i] != '1') { Serial.println("ERR binary digit"); return; }
      word = uint16_t((word << 1) | (arg[1][i] - '0'));
    }
    transmit = true;
  }
  if (!transmit) { Serial.println("ERR command; use help"); return; }
  if (queuePacket(word)) printPacket("QUEUED", word, 0);
  else Serial.println("ERR TX queue full; packet not queued");
}

void drainEvents() {
  comm::PacketLink::Event event;
  for (;;) {
    portENTER_CRITICAL(&linkMux);
    bool available = packetLink.nextEvent(event);
    portEXIT_CRITICAL(&linkMux);
    if (!available) break;
    if (event.kind == comm::PacketLink::TX_START) printPacket("TX_START", event.word, event.cycle);
    else if (event.kind == comm::PacketLink::TX_DONE) printPacket("TX_DONE", event.word, event.cycle);
    else if (!comm::validPacket(event.word)) {
      ++rxBad; printPacket("RX_DROP", event.word, event.cycle);
    } else if (comm::destination(event.word) != comm::SELF_ADDR) {
      ++rxOther; printPacket("RX_OTHER (not stored)", event.word, event.cycle);
    } else {
      ++rxGood; storedValid = true; storedPacket = event.word;
      printPacket("RX_OK (stored)", event.word, event.cycle);
      uint8_t src = comm::source(event.word);
      if (autoEcho && src != comm::SELF_ADDR) {
        uint16_t reply = comm::makePacket(src, comm::payload(event.word));
        if (queuePacket(reply)) printPacket("ECHO_QUEUED", reply, event.cycle);
        else { ++echoDropped; Serial.println("ERR echo TX queue full"); }
      }
    }
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(PIN_NET_CLK, OUTPUT); pinMode(PIN_LINK_TX, OUTPUT);
  digitalWrite(PIN_NET_CLK, LOW); digitalWrite(PIN_LINK_TX, LOW);
  pinMode(PIN_LINK_RX, INPUT_PULLDOWN);
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  netTimer = timerBegin(1000000);  // 1 MHz timer tick, not the output clock
#else
  netTimer = timerBegin(0, 80, true);  // Arduino-ESP32 2.x, classic 80 MHz APB
#endif
  if (!netTimer) {
    Serial.println("FATAL timer allocation failed");
    while (true) delay(1000);
  }
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  timerAttachInterrupt(netTimer, &onHalfPeriod);
  timerAlarm(netTimer, HALF_PERIOD_US, true, 0);
#else
  timerAttachInterrupt(netTimer, &onHalfPeriod, true);
  timerAlarmWrite(netTimer, HALF_PERIOD_US, true);
  timerAlarmEnable(netTimer);
#endif
  Serial.printf("READY GPIO%u=CLK, GPIO%u=TX, GPIO%u=RX; addr=2\n",
                (unsigned)PIN_NET_CLK, (unsigned)PIN_LINK_TX, (unsigned)PIN_LINK_RX);
  showHelp();
}

void loop() {
  static char line[96];
  static unsigned length = 0;
  static bool overflow = false;
  for (unsigned budget = 0; budget < 64 && Serial.available(); ++budget) {
    char c = char(Serial.read());
    if (c == '\r') continue;
    if (c == '\n') {
      if (overflow) Serial.println("ERR line too long; discarded");
      else { line[length] = 0; handleLine(line); }
      length = 0; overflow = false;
    } else if (!overflow) {
      if (length + 1 < sizeof(line)) line[length++] = c;
      else overflow = true;
    }
  }
  drainEvents();
  delay(1);  // serial/main loop only; hardware timer continues independently
}
