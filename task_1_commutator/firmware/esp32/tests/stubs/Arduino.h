#pragma once
#include <cstdint>
#include <cstdarg>
#include <cstdio>
#include <string>
#if !defined(CONFIG_IDF_TARGET_ESP32S3) && !defined(CONFIG_IDF_TARGET_ESP32)
#define CONFIG_IDF_TARGET_ESP32 1
#endif
#define ARDUINO_ISR_ATTR
#define LOW 0
#define HIGH 1
#define OUTPUT 1
#define INPUT_PULLDOWN 2
using portMUX_TYPE=int;
#define portMUX_INITIALIZER_UNLOCKED 0
#define portENTER_CRITICAL(x) ((void)(x))
#define portEXIT_CRITICAL(x) ((void)(x))
#define portENTER_CRITICAL_ISR(x) ((void)(x))
#define portEXIT_CRITICAL_ISR(x) ((void)(x))
struct MockSerial {
 std::string input,output;
 void begin(unsigned) {}
 int available() { return int(input.size()); }
 int read() { unsigned char c=input[0];input.erase(0,1);return c; }
 void println(const char *s) {output+=s;output+='\n';}
 void printf(const char *fmt,...) {char buf[512];va_list ap;va_start(ap,fmt);vsnprintf(buf,sizeof(buf),fmt,ap);va_end(ap);output+=buf;}
};
extern MockSerial Serial;
extern int pins[40];
inline void digitalWrite(unsigned p,int value) {pins[p]=value;}
inline int digitalRead(unsigned p) {return pins[p];}
inline void pinMode(unsigned,int) {}
inline void delay(unsigned) {}
struct hw_timer_t {};
extern hw_timer_t mockTimer;
extern uint64_t alarmPeriod;
extern void (*timerCallback)();
#include "esp_arduino_version.h"
#if ESP_ARDUINO_VERSION_MAJOR >= 3
inline hw_timer_t *timerBegin(uint32_t f) {return f==1000000 ? &mockTimer : nullptr;}
inline void timerAttachInterrupt(hw_timer_t*,void(*cb)()) {timerCallback=cb;}
inline void timerAlarm(hw_timer_t*,uint64_t t,bool,uint64_t) {alarmPeriod=t;}
#else
inline hw_timer_t *timerBegin(uint8_t,uint16_t,bool) {return &mockTimer;}
inline void timerAttachInterrupt(hw_timer_t*,void(*cb)(),bool) {timerCallback=cb;}
inline void timerAlarmWrite(hw_timer_t*,uint64_t t,bool) {alarmPeriod=t;}
inline void timerAlarmEnable(hw_timer_t*) {}
#endif
