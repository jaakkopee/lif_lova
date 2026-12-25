#include "App.h"
#include "MidiRouter.h"
#import  <Cocoa/Cocoa.h>
#include <iostream>
#include <string>

int main(int argc, char** argv) {
    // Check for --list-devices option
    if (argc > 1) {
        std::string arg = argv[1];
        if (arg == "--list-devices") {
            MidiRouter router;
            auto inputPorts = router.portNames();
            auto outputPorts = router.outputPortNames();
            
            std::cout << "MIDI Input Devices:\n";
            if (inputPorts.empty()) {
                std::cout << "  (none)\n";
            } else {
                for (size_t i = 0; i < inputPorts.size(); ++i) {
                    std::cout << "  " << i << ": " << inputPorts[i] << "\n";
                }
            }
            
            std::cout << "\nMIDI Output Devices:\n";
            if (outputPorts.empty()) {
                std::cout << "  (none)\n";
            } else {
                for (size_t i = 0; i < outputPorts.size(); ++i) {
                    std::cout << "  " << i << ": " << outputPorts[i] << "\n";
                }
            }
            
            return 0;
        }
    }
    
    // Cocoa requires NSApplication to be initialised before any window
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp activateIgnoringOtherApps:YES];

    App app;
    if (!app.init()) return 1;
    app.run();
    return 0;
}
