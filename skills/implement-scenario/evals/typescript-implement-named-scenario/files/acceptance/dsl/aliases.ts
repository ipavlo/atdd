/** Maps test aliases ("alice", "trip") to values unique to this test run. */
export class Aliases {
  private readonly suffix = Math.random().toString(36).slice(2, 7);
  private readonly toReal = new Map<string, string>();

  /** "alice" -> "alice-k3f9x" (stable within one test). */
  real(alias: string): string {
    let value = this.toReal.get(alias);
    if (!value) {
      value = `${alias}-${this.suffix}`;
      this.toReal.set(alias, value);
    }
    return value;
  }
}
