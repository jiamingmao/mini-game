//! Shared ABI for WebAssembly and native callers. See include/ripple.h.

use crate::Board;

/// Returns a new board or null for an invalid size.
#[unsafe(no_mangle)]
pub extern "C" fn ripple_new(size: u32, seed: u32) -> *mut Board {
    Board::new(size as usize, seed)
        .map(Box::new)
        .map_or(std::ptr::null_mut(), Box::into_raw)
}

/// # Safety
/// Pass null or a live handle from ripple_new. No other users may access
/// the handle during or after this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ripple_free(board: *mut Board) {
    if !board.is_null() {
        drop(unsafe { Box::from_raw(board) });
    }
}

/// # Safety
/// Pass null or a live handle from ripple_new with exclusive access.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ripple_reveal(board: *mut Board, index: u32) -> u32 {
    unsafe { board.as_mut() }.map_or(0, |b| b.reveal(index as usize).len() as u32)
}

/// # Safety
/// Pass null or a live handle from ripple_new with no concurrent writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ripple_event(board: *const Board, offset: u32) -> u32 {
    unsafe { board.as_ref() }
        .and_then(|b| b.events.get(offset as usize))
        .map_or(0, |e| {
            (u32::from(e.wave) << 24) | (u32::from(e.color) << 16) | e.index as u32
        })
}

/// # Safety
/// Pass null or a live handle from ripple_new with no concurrent writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ripple_cell(board: *const Board, index: u32) -> u32 {
    unsafe { board.as_ref() }
        .and_then(|b| b.cell(index as usize))
        .map_or(0, u32::from)
}
