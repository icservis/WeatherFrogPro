// A Map that forgets the least recently used key once it is full.
export class Lru {
  #map = new Map();
  #max;

  constructor(max) {
    this.#max = max;
  }

  get(key) {
    const found = this.#map.get(key);
    if (found !== undefined) this.set(key, found);
    return found;
  }

  set(key, value) {
    this.#map.delete(key);
    this.#map.set(key, value);
    if (this.#map.size > this.#max) this.#map.delete(this.#map.keys().next().value);
  }

  delete(key) {
    this.#map.delete(key);
  }
}
