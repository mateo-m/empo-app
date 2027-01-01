// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

#import <Foundation/Foundation.h>
#import <xpc/xpc.h>

// Puts the memory of this process in the block that the app lent it
// (EmpoGameProcessMemory* keys). Call it before the core opens. Returns
// nil, or why the process keeps its own memory.
NSString *_Nullable EmpoUseAppMemory(xpc_object_t _Nonnull memory);

// Call it before the core opens, for a core that draws with mipmaps. A
// texture in the app's memory has 1 level, so a texture with more levels
// then stays in the memory of this process.
void EmpoKeepMipmaps(void);
