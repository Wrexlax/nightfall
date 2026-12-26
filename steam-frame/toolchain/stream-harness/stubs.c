#include "Limelight-internal.h"
int PltCreateMutex(PLT_MUTEX* m) { return 0; }
void PltDeleteMutex(PLT_MUTEX* m) {}
void PltLockMutex(PLT_MUTEX* m) {}
void PltUnlockMutex(PLT_MUTEX* m) {}
int PltCreateConditionVariable(PLT_COND* c, PLT_MUTEX* m) { return 0; }
void PltDeleteConditionVariable(PLT_COND* c) {}
void PltSignalConditionVariable(PLT_COND* c) {}
void PltWaitForConditionVariable(PLT_COND* c, PLT_MUTEX* m) {}
bool LiGetCurrentHostDisplayHdrMode(void) { return false; }
