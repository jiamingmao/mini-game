#ifndef RIPPLE_H
#define RIPPLE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Size is a side length in [2,16]. Returns NULL for an invalid size.
 * Access a handle serially and free it exactly once. NULL is a safe no-op. */
void *ripple_new(uint32_t size, uint32_t seed);
void ripple_free(void *board);

/* Indices are zero-based and row-major. Returns a visible color (1..4)
 * or zero for hidden or invalid cells. */
uint32_t ripple_cell(const void *board, uint32_t index);

/* Opens the matching four-connected component and replaces the event list.
 * Returns its length, zero for an invalid or previously opened cell. */
uint32_t ripple_reveal(void *board, uint32_t index);

/* Event at zero-based offset in the latest reveal, or zero if out of range.
 * Bits 0..15 = index, 16..23 = color, 24..31 = wave, starting at wave 0. */
uint32_t ripple_event(const void *board, uint32_t offset);

#ifdef __cplusplus
}
#endif
#endif
