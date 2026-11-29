import type { ExpenseSplittingDriver, GroupId, MemberId } from '../drivers';
import { Aliases } from './aliases';

/**
 * Per-test state shared by the DSL objects: aliases, and the ids the system
 * handed out for members and groups. Never shared between tests.
 */
export class DslContext {
  readonly aliases = new Aliases();
  private readonly memberIds = new Map<string, MemberId>();
  private readonly groups = new Map<string, { id: GroupId; members: string[] }>();

  constructor(readonly driver: ExpenseSplittingDriver) {}

  async ensureMember(member: string): Promise<MemberId> {
    let id = this.memberIds.get(member);
    if (!id) {
      id = await this.driver.registerMember(this.aliases.real(member));
      this.memberIds.set(member, id);
    }
    return id;
  }

  rememberGroup(group: string, id: GroupId, members: string[]) {
    this.groups.set(group, { id, members: [...members] });
  }

  group(group: string): { id: GroupId; members: string[] } {
    const g = this.groups.get(group);
    if (!g) throw new Error(`group "${group}" was not created in this test (call groups.createGroup first)`);
    return g;
  }

  memberId(member: string): MemberId {
    const id = this.memberIds.get(member);
    if (!id) throw new Error(`member "${member}" was not registered in this test`);
    return id;
  }

  /** Translates a system id back to the test's alias. */
  memberAlias(id: MemberId): string {
    for (const [alias, value] of this.memberIds) if (value === id) return alias;
    return `<unknown member ${id}>`;
  }
}

export const toCents = (amount: number): number => Math.round(amount * 100);

export const formatMoney = (cents: number, { signed = false } = {}): string => {
  const abs = (Math.abs(cents) / 100).toFixed(2);
  if (cents < 0) return `−${abs}`;
  return signed && cents > 0 ? `+${abs}` : abs;
};
