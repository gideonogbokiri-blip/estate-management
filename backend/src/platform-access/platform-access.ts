import type { Prisma } from '../generated/prisma/client.js';
import type { PrismaService } from '../prisma/prisma.service.js';

export const PLATFORM_SUPER_ADMIN = 'platform_super_admin';

type GrantReader = PrismaService | Prisma.TransactionClient;

/**
 * True when the actor holds the platform-wide super-admin role.
 *
 * Platform super admin is a PlatformRoleGrant string, not an EstateRole. It is
 * deliberately not represented as an estate membership: platform staff oversee
 * every estate without belonging to any one of them.
 *
 * The defensive catch keeps this safe in unit tests whose fake Prisma objects
 * do not implement the platformRoleGrant delegate. A missing delegate means
 * "not a platform super admin", never an automatic bypass.
 */
export async function isPlatformSuperAdmin(
  prisma: GrantReader,
  actorUserId: string | undefined | null,
): Promise<boolean> {
  if (!actorUserId) return false;
  try {
    const grant = await prisma.platformRoleGrant.findUnique({
      where: {
        userId_roleKey: { userId: actorUserId, roleKey: PLATFORM_SUPER_ADMIN },
      },
      select: { id: true },
    });
    return grant !== null;
  } catch {
    return false;
  }
}

/** Widest estate role used when a platform super admin bypasses an estate gate. */
export const SUPER_ADMIN_ESTATE_ROLE = 'ESTATE_ADMINISTRATOR';
