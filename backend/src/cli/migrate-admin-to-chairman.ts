import 'dotenv/config';
import { PrismaService } from '../prisma/prisma.service.js';

const CONFIRMATION = '--confirm-admin-to-chairman';

async function main() {
  if (!process.argv.includes(CONFIRMATION)) {
    throw new Error(`Usage: npm run migrate:admin-to-chairman -- ${CONFIRMATION} [--allow-remote-demo-seed]`);
  }
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) throw new Error('DATABASE_URL must be configured.');
  const host = new URL(connectionString).hostname.toLowerCase();
  if (!['localhost', '127.0.0.1', '::1'].includes(host)
    && !process.argv.includes('--allow-remote-demo-seed')) {
    throw new Error('Pass --allow-remote-demo-seed for the hosted database.');
  }

  const prisma = new PrismaService();
  try {
    const admins = await prisma.estateMembership.findMany({
      where: { role: 'ESTATE_ADMINISTRATOR' },
      select: { id: true, estateId: true, userId: true },
    });

    let converted = 0;
    let merged = 0;
    for (const admin of admins) {
      const chairman = await prisma.estateMembership.findUnique({
        where: {
          estateId_userId_role: {
            estateId: admin.estateId,
            userId: admin.userId,
            role: 'ESTATE_CHAIRMAN',
          },
        },
        select: { id: true },
      });
      if (chairman) {
        // The same person already chairs this estate; keep one active role.
        await prisma.estateMembership.update({
          where: { id: chairman.id },
          data: { status: 'ACTIVE' },
        });
        await prisma.estateMembership.delete({ where: { id: admin.id } });
        merged += 1;
      } else {
        await prisma.estateMembership.update({
          where: { id: admin.id },
          data: { role: 'ESTATE_CHAIRMAN', status: 'ACTIVE' },
        });
        converted += 1;
      }
    }

    const remaining = await prisma.estateMembership.count({
      where: { role: 'ESTATE_ADMINISTRATOR' },
    });
    process.stdout.write(
      `Estate admin migration complete: ${converted} converted, ${merged} merged, ${remaining} remaining.\n`,
    );
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  process.stderr.write(`${error instanceof Error ? error.message : 'Admin migration failed.'}\n`);
  process.exitCode = 1;
});
