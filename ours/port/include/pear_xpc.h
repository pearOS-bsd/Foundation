// SPDX-License-Identifier: BSD-2-Clause
// libxpc SPI that NSXPCConnection.m calls.
#include <xpc/xpc.h>
#include <mach/message.h>
extern void xpc_connection_get_audit_token(xpc_connection_t connection, audit_token_t *token);
