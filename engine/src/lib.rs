//! A square board with four colors. Cell indices are zero-based and row-major.

pub mod ffi;

#[cfg(test)]
mod tests;

/// A single newly visible ball. Events with the same wave can animate together.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Event {
    pub index: usize,
    pub color: u8,
    /// Shortest distance from the selected ball through matching neighbors.
    pub wave: u8,
}

pub struct Board {
    size: usize,
    colors: Vec<u8>,
    open: Vec<bool>,
    events: Vec<Event>,
}

impl Board {
    /// The same seed and side length (2..=16) give the same board on all targets.
    pub fn new(size: usize, seed: u32) -> Option<Self> {
        // At most 256 balls, so even a winding path fits the one-byte wave.
        if !(2..=16).contains(&size) {
            return None;
        }
        let mut state = u64::from(seed);
        let mut colors = Vec::with_capacity(size * size);
        for index in 0..size * size {
            let roll = next_random(&mut state);
            let x = index % size;
            // Occasionally copy a neighbor to create clusters amid singletons.
            let color = match roll & 15 {
                0..=2 if x > 0 => colors[index - 1],
                3..=5 if index >= size => colors[index - size],
                _ => 1 + ((roll >> 4) & 3) as u8,
            };
            colors.push(color);
        }
        Some(Self::with_colors(size, colors))
    }

    fn with_colors(size: usize, colors: Vec<u8>) -> Self {
        Self {
            size,
            colors,
            open: vec![false; size * size],
            events: Vec::with_capacity(size * size),
        }
    }

    pub fn size(&self) -> usize {
        self.size
    }

    /// Returns the visible color (1..=4), or None for a hidden or invalid cell.
    pub fn cell(&self, index: usize) -> Option<u8> {
        self.open.get(index)?.then(|| self.colors[index])
    }

    /// Opens one whole four-connected group, returning events in wave order.
    /// An invalid or already open cell produces an empty event list.
    pub fn reveal(&mut self, index: usize) -> &[Event] {
        self.events.clear();
        let Some(&color) = self.colors.get(index) else {
            return &[];
        };
        self.visit(index, color, 0);

        // The event buffer doubles as the FIFO queue. Marking a cell open
        // when enqueued prevents duplicate events where two paths meet.
        let mut cursor = 0;
        while cursor < self.events.len() {
            let Event { index, wave, .. } = self.events[cursor];
            cursor += 1;
            let x = index % self.size;
            let wave = wave.saturating_add(1);
            if index >= self.size {
                self.visit(index - self.size, color, wave);
            }
            if index + self.size < self.colors.len() {
                self.visit(index + self.size, color, wave);
            }
            if x > 0 {
                self.visit(index - 1, color, wave);
            }
            if x + 1 < self.size {
                self.visit(index + 1, color, wave);
            }
        }
        &self.events
    }

    fn visit(&mut self, index: usize, color: u8, wave: u8) {
        if !self.open[index] && self.colors[index] == color {
            self.open[index] = true;
            self.events.push(Event { index, color, wave });
        }
    }
}

// SplitMix64 uses fixed-width wrapping operations, including for seed zero.
fn next_random(state: &mut u64) -> u64 {
    *state = state.wrapping_add(0x9e37_79b9_7f4a_7c15);
    let mut z = *state;
    z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
    z ^ (z >> 31)
}
