#include <Adafruit_NeoPixel.h>

// Uno R3, 8 WS2812B pixels on D6. Send one line at a time, wait for reply.
const uint8_t COUNT = 8;
Adafruit_NeoPixel strip(COUNT, 6, NEO_GRB + NEO_KHZ800);
char line[16];
uint8_t used = 0;
bool invalid = false, lit = false;
unsigned long lastSeen = 0;

void paint(uint8_t r, uint8_t g, uint8_t b) {
  for (uint8_t i = 0; i < COUNT; ++i) strip.setPixelColor(i, r, g, b);
  strip.show();
  lit = r || g || b;
}

bool parseRGB(const char *s, uint8_t *rgb) {
  for (uint8_t i = 0; i < 3; ++i) {
    uint16_t v = 0;
    uint8_t digits = 0;
    while (*s >= '0' && *s <= '9') {
      v = v * 10 + (*s++ - '0');
      if (++digits > 3 || v > 255) return false;
    }
    if (!digits || *s++ != (i < 2 ? ',' : 0)) return false;
    rgb[i] = (v * 48 + 127) / 255; // limit brightness on USB
  }
  return true;
}

void setup() {
  Serial.begin(115200);
  strip.begin();
  paint(0,0,0);
  Serial.println(F("WINDCHIME_RGB"));
}

void loop() {
  if (lit && millis() - lastSeen >= 5000UL) paint(0,0,0);
  if (!Serial.available()) return;
  char c = Serial.read();
  if (c != '\n') {
    if (used >= sizeof(line)-1 || !c) invalid = true;
    else line[used++] = c;
    return;
  }
  if (used && line[used-1] == '\r') --used;
  line[used] = 0;
  uint8_t rgb[3];
  if (!invalid && !strcmp(line, "PING")) {
    lastSeen = millis();
    Serial.println(F("WINDCHIME_RGB"));
  } else if (!invalid && parseRGB(line, rgb)) {
    lastSeen = millis();
    paint(rgb[0], rgb[1], rgb[2]);
    Serial.println(F("OK"));
  } else {
    Serial.println(F("ERR"));
  }
  used = 0;
  invalid = false;
}
