import type { DslContext } from './context';

export class Groups {
  constructor(private readonly ctx: DslContext) {}

  /** Creates a group with these members, registering members that are new. */
  async createGroup(group: string, members: string[]) {
    const memberIds = [];
    for (const member of members) memberIds.push(await this.ctx.ensureMember(member));
    const id = await this.ctx.driver.createGroup(this.ctx.aliases.real(group), memberIds);
    this.ctx.rememberGroup(group, id, members);
  }

  /** Registers a member who is not (necessarily) in any group. */
  async registerMember(member: string) {
    await this.ctx.ensureMember(member);
  }
}
