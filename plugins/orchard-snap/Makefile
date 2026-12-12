CXXFLAGS ?= -O2
CXXFLAGS += -shared -fPIC -std=c++2b -Wno-c++11-narrowing
# no STB_GNU_UNIQUE symbols: glibc never unloads a library that has them, so `hyprctl plugin
# unload` + `load` of the same path would quietly bring back the old code
CXXFLAGS += -fno-gnu-unique
INCLUDES = `pkg-config --cflags pixman-1 libdrm hyprland libinput libudev wayland-server xkbcommon`

orchard-snap.so: main.cpp
	$(CXX) $(CXXFLAGS) $(LDFLAGS) $(INCLUDES) $< -o $@

clean:
	rm -f orchard-snap.so

.PHONY: clean
