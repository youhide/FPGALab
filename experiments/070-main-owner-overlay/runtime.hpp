#pragma once

// Opt-in integration candidate. No caller starts a guest automatically.
#ifdef FPGALAB_OWNER_ENABLED
void fpgalab_owner_invalidate();
void fpgalab_owner_poll();
bool fpgalab_owner_activate_explicit(bool recognized_v3,
                                    const char* launcher,
                                    const char* guest);
#else
inline void fpgalab_owner_invalidate() {}
inline void fpgalab_owner_poll() {}
#endif
