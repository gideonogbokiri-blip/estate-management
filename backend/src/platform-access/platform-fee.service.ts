import { BadRequestException, Injectable } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { LedgerService } from '../properties/ledger.service.js';
import { PrismaService } from '../prisma/prisma.service.js';

export const PLATFORM_FEE_SETTING_KEY = 'platform_fee_rate';

/**
 * Platform commission on resident payments. The rate is stored as a platform
 * setting so it can be changed from the super-admin console without a deploy.
 * Fee journals are posted with estateId = null: this is platform revenue, not
 * estate money.
 */
@Injectable()
export class PlatformFeeService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
  ) {}

  async rate(): Promise<Prisma.Decimal> {
    const setting = await this.prisma.platformSetting.findUnique({
      where: { key: PLATFORM_FEE_SETTING_KEY },
      select: { value: true },
    });
    const raw = setting?.value ?? process.env.PLATFORM_FEE_RATE ?? '0.02';
    const rate = new Prisma.Decimal(raw);
    if (rate.lt(0) || rate.gt('0.5')) {
      throw new BadRequestException('Platform fee rate must be between 0 and 50%.');
    }
    return rate;
  }

  async setRate(raw: string): Promise<string> {
    const rate = new Prisma.Decimal(raw);
    if (rate.lt(0) || rate.gt('0.5')) {
      throw new BadRequestException('Platform fee rate must be between 0 and 50%.');
    }
    const value = rate.toString();
    await this.prisma.platformSetting.upsert({
      where: { key: PLATFORM_FEE_SETTING_KEY },
      create: { key: PLATFORM_FEE_SETTING_KEY, value },
      update: { value },
    });
    return value;
  }

  feeFor(amount: Prisma.Decimal, rate: Prisma.Decimal): Prisma.Decimal {
    return amount.mul(rate).toDecimalPlaces(2, Prisma.Decimal.ROUND_HALF_UP);
  }

  account(currency: string): string {
    return `PLATFORM_REVENUE:${currency.toUpperCase()}`;
  }

  /** Posts a balanced fee journal inside the caller's existing transaction. */
  async postFee(
    tx: Prisma.TransactionClient,
    input: {
      reference: string;
      sourceType: string;
      description: string;
      debitAccount: string;
      currency: string;
      amount: Prisma.Decimal;
      occurredAt?: Date;
    },
  ): Promise<{ journalId: string; fee: Prisma.Decimal } | null> {
    const fee = this.feeFor(input.amount, await this.rate());
    if (fee.lte(0)) return null;
    const journalId = await this.ledger.post(tx, {
      estateId: null,
      reference: `JRN-FEE-${input.reference}`,
      sourceType: input.sourceType.slice(0, 40),
      description: input.description.slice(0, 300),
      currency: input.currency,
      debitAccount: input.debitAccount,
      creditAccount: this.account(input.currency),
      amount: fee,
      occurredAt: input.occurredAt,
    });
    return { journalId, fee };
  }
}
