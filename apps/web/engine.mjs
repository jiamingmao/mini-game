// The Rust ABI is shared with the native app, see engine/include/ripple.h.
export class Engine {
  #api;
  #board = 0;

  constructor(wasm) {
    this.#api = wasm;
  }

  reset(size, seed = crypto.getRandomValues(new Uint32Array(1))[0]) {
    const board = this.#api.ripple_new(size, seed);
    if (!board) throw new RangeError('Unsupported board size');
    this.#api.ripple_free(this.#board);
    this.#board = board;
  }

  reveal(index) {
    const count = this.#api.ripple_reveal(this.#board, index);
    // Copy now. Another click can replace the Rust buffer during an animation.
    return Array.from({ length: count }, (_, offset) => {
      const event = this.#api.ripple_event(this.#board, offset);
      return { index: event & 0xffff, color: (event >>> 16) & 0xff, wave: event >>> 24 };
    });
  }

  dispose() {
    this.#api.ripple_free(this.#board);
    this.#board = 0;
  }
}
