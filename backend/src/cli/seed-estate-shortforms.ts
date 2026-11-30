import 'dotenv/config';
import { PrismaService } from '../prisma/prisma.service.js';
import { estateShortform } from '../auth/estate-shortform.js';

const CONFIRMATION = '--confirm-estate-shortforms';

async function main() {
  if (!process.argv.includes(CONFIRMATION)) {
    throw new Error(`Usage: npm run seed:estate-shortforms -- ${CONFIRMATION} [--allow-remote-demo-seed]`);
  }
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) throw new Error('DATABASE_URL must be configured.');
  const configHost = new URL(connectionString).hostname.toLowerCase();
  if (!['localhost', '127.0.0.1', '::1'].includes(configHost)
    && !process.argv.includes('--allow-remote-demo-seed')) {
    throw new Error('Pass --allow-remote-demo-seed for the hosted database.');
  }

  const prisma = new PrismaService();
  try {
    const estates = await prisma.estate.findMany({
      where: { status: 'ACTIVE', loginShortform: null },
      select: { id: true, name: true, estateCode: true },
      orderBy: { createdAt: 'asc' },
    });
    let updated = 0;
    for (const estate of estates) {
      let shortform = estateShortform(estate.name);
      const taken = await prisma.estate.findUnique({
        where: { loginShortform: shortform }, select: { id: true },
      });
      if (taken) shortform = `${shortform}-${estate.estateCode.slice(4, 8)}`;
      await prisma.estate.update({
        where: { id: estate.id }, data: { loginShortform: shortform },
      });
      updated += 1;
      process.stdout.write(`${estate.name} -> ${shortform}\n`);
    }
    process.stdout.write(`Estate shortforms assigned: ${updated}\n`);
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  process.stderr.write(`${error instanceof Error ? error.message : 'Shortform seed failed.'}\n`);
  process.exitCode = 1;
});
