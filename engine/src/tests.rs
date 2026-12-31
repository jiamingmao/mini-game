use super::{ffi::*, Board};

#[test]
fn no_diagonal_or_row_wrap_and_no_duplicate_reveals() {
    let mut board = Board::with_colors(
        4,
        vec![
            1, 1, 2, 1, //
            1, 1, 2, 2, //
            2, 1, 2, 3, //
            1, 2, 1, 1,
        ],
    );
    assert!((0..16).all(|i| board.cell(i).is_none()));
    let events = board.reveal(0);
    assert!(events.iter().all(|e| e.color == 1));
    let waves: Vec<_> = events.iter().map(|e| (e.index, e.wave)).collect();
    assert_eq!(waves, [(0, 0), (4, 1), (1, 1), (5, 2), (9, 3)]);
    assert!(board.reveal(5).is_empty());
    assert!(board.reveal(usize::MAX).is_empty());
    for i in 0..16 {
        let expected = [0, 1, 4, 5, 9].contains(&i).then_some(1);
        assert_eq!(board.cell(i), expected);
    }
    assert_eq!(board.reveal(14).len(), 2);
    assert_eq!(board.cell(15), Some(1));
    assert_eq!(board.cell(0), Some(1));
}

#[test]
fn waves_follow_the_matching_path_around_obstacles() {
    let mut board = Board::with_colors(3, vec![3, 2, 3, 3, 2, 3, 3, 3, 3]);
    let events = board.reveal(0);
    assert_eq!(events.len(), 7);
    assert_eq!((events[6].index, events[6].wave), (2, 6));
}

#[test]
fn largest_uniform_board_opens_once_in_shortest_distance_order() {
    let mut board = Board::with_colors(16, vec![4; 256]);
    let events = board.reveal(8 * 16 + 8);
    assert_eq!(events.len(), 256);
    assert!(events.windows(2).all(|pair| pair[0].wave <= pair[1].wave));
    for e in events {
        let distance = (e.index % 16).abs_diff(8) + (e.index / 16).abs_diff(8);
        assert_eq!(usize::from(e.wave), distance);
    }
    assert!((0..256).all(|i| board.cell(i) == Some(4)));
}

#[test]
fn seeded_boards_are_reproducible_and_every_cell_can_be_opened() {
    for size in 2..=16 {
        for seed in [0, 1, u32::MAX] {
            let mut board = Board::new(size, seed).unwrap();
            assert_eq!(board.colors, Board::new(size, seed).unwrap().colors);
            let count = board.size().pow(2);
            let total: usize = (0..count).map(|i| board.reveal(i).len()).sum();
            assert_eq!(total, count);
            assert!((0..count).all(|i| matches!(board.cell(i), Some(1..=4))));
        }
    }
}

#[test]
fn abi_packs_events_and_clears_them_on_repeated_click() {
    let board = ripple_new(8, 4);
    assert!(!board.is_null());
    // SAFETY: this test owns the live handle until free.
    unsafe {
        assert_eq!(ripple_cell(board, 0), 0);
        assert_eq!(ripple_reveal(board, 0), 8);
        assert_eq!(ripple_event(board, 0), 0x0001_0000);
        assert_eq!(ripple_event(board, 1), 0x0101_0008);
        assert_eq!(ripple_event(board, 8), 0);
        assert_eq!(ripple_cell(board, 8), 1);
        assert_eq!(ripple_reveal(board, 8), 0);
        assert_eq!(ripple_event(board, 0), 0);
        assert_eq!(ripple_reveal(board, u32::MAX), 0);
        assert_eq!(ripple_cell(board, u32::MAX), 0);
        ripple_free(board);
    }
}

#[test]
fn abi_rejects_invalid_sizes_and_handles_null() {
    for size in [0, 1, 17, u32::MAX] {
        assert!(ripple_new(size, 0).is_null());
    }
    let null = std::ptr::null_mut();
    // SAFETY: all ABI functions explicitly accept null handles.
    unsafe {
        assert_eq!(ripple_reveal(null, 0), 0);
        assert_eq!(ripple_event(null, 0), 0);
        assert_eq!(ripple_cell(null, 0), 0);
        ripple_free(null);
    }
}
