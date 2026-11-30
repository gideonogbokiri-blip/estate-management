import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { PlatformFeeService } from '../platform-access/platform-fee.service.js';

const SUPER_ADMIN = 'platform_super_admin';
const REVIEWER = 'platform_application_reviewer';
const ASSIGNABLE_ROLES = [SUPER_ADMIN, REVIEWER] as const;

@Injectable()
export class PlatformAdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly fees: PlatformFeeService,
  ) {}

  async team(actorUserId: string) {
    await this.requireReviewer(actorUserId);
    const grants = await this.prisma.platformRoleGrant.findMany({
      orderBy: [{ roleKey: 'asc' }, { createdAt: 'asc' }],
      select: { userId: true, roleKey: true, createdAt: true },
      take: 500,
    });
    const users = await this.prisma.user.findMany({
      where: { id: { in: [...new Set(grants.map((grant) => grant.userId))] } },
      select: { id: true, emailNormalized: true, displayName: true, status: true },
      orderBy: { displayName: 'asc' },
    });
    return {
      items: users.map((user) => ({
        userId: user.id,
        email: user.emailNormalized,
        displayName: user.displayName,
        accountStatus: user.status,
        roles: grants
          .filter((grant) => grant.userId === user.id)
          .map((grant) => grant.roleKey),
      })),
    };
  }

  async candidateUsers(actorUserId: string, search: string) {
    await this.requireSuperAdmin(actorUserId);
    const term = search?.trim();
    const users = await this.prisma.user.findMany({
      where: {
        status: 'ACTIVE',
        ...(term ? { OR: [
          { emailNormalized: { contains: term, mode: 'insensitive' } },
          { displayName: { contains: term, mode: 'insensitive' } },
        ] } : {}),
      },
      select: { id: true, emailNormalized: true, displayName: true },
      orderBy: { displayName: 'asc' },
      take: 20,
    });
    return { items: users.map((user) => ({ userId: user.id, email: user.emailNormalized, displayName: user.displayName })) };
  }

  async grantRole(actorUserId: string, targetUserId: string, roleKey: string) {
    await this.requireSuperAdmin(actorUserId);
    if (!(ASSIGNABLE_ROLES as readonly string[]).includes(roleKey)) {
      throw new BadRequestException('Unsupported platform role.');
    }
    const user = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { id: true, status: true, emailNormalized: true },
    });
    if (!user) throw new NotFoundException('Account not found.');
    if (user.status !== 'ACTIVE') throw new BadRequestException('Only active accounts can hold platform roles.');
    const grant = await this.prisma.platformRoleGrant.upsert({
      where: { userId_roleKey: { userId: targetUserId, roleKey } },
      update: {},
      create: { userId: targetUserId, roleKey, grantedById: actorUserId },
    });
    await this.audit(actorUserId, 'platform.role.granted', grant.id, { roleKey, targetUserId, email: user.emailNormalized });
    return { userId: targetUserId, roleKey, granted: true };
  }

  async revokeRole(actorUserId: string, targetUserId: string, roleKey: string) {
    await this.requireSuperAdmin(actorUserId);
    if (!(ASSIGNABLE_ROLES as readonly string[]).includes(roleKey)) {
      throw new BadRequestException('Unsupported platform role.');
    }
    if (actorUserId === targetUserId && roleKey === SUPER_ADMIN) {
      throw new BadRequestException('You cannot revoke your own platform super administrator role.');
    }
    const grant = await this.prisma.platformRoleGrant.findUnique({
      where: { userId_roleKey: { userId: targetUserId, roleKey } },
      select: { id: true },
    });
    if (!grant) throw new NotFoundException('Platform role grant not found.');
    if (roleKey === SUPER_ADMIN) {
      const remaining = await this.prisma.platformRoleGrant.count({ where: { roleKey: SUPER_ADMIN } });
      if (remaining <= 1) throw new BadRequestException('At least one platform super administrator must remain.');
    }
    await this.prisma.platformRoleGrant.delete({ where: { id: grant.id } });
    await this.audit(actorUserId, 'platform.role.revoked', grant.id, { roleKey, targetUserId });
    return { userId: targetUserId, roleKey, revoked: true };
  }

  async estates(actorUserId: string, query: { search?: string; status?: string; page: number; pageSize: number }) {
    await this.requireReviewer(actorUserId);
    const search = query.search?.trim();
    const where: Prisma.EstateWhereInput = {
      ...(query.status ? { status: query.status as Prisma.EnumEstateStatusFilter['equals'] } : {}),
      ...(search ? { OR: [
        { name: { contains: search, mode: 'insensitive' } },
        { estateCode: { contains: search, mode: 'insensitive' } },
        { state: { contains: search, mode: 'insensitive' } },
      ] } : {}),
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.estate.findMany({
        where,
        select: {
          id: true, estateCode: true, name: true, estateType: true, address: true,
          state: true, status: true, activatedAt: true,
          _count: { select: { memberships: true, properties: true } },
        },
        orderBy: { createdAt: 'desc' },
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.prisma.estate.count({ where }),
    ]);
    return {
      items: rows.map((estate) => ({
        id: estate.id,
        estateCode: estate.estateCode,
        name: estate.name,
        estateType: estate.estateType,
        address: estate.address,
        state: estate.state,
        status: estate.status,
        activatedAt: estate.activatedAt.toISOString(),
        memberCount: estate._count.memberships,
        propertyCount: estate._count.properties,
      })),
      total,
      page: query.page,
      pageSize: query.pageSize,
    };
  }

  async feeSettings(actorUserId: string) {
    await this.requireSuperAdmin(actorUserId);
    return { platformFeeRate: (await this.fees.rate()).toString() };
  }

  async updateFeeSettings(actorUserId: string, rate: string) {
    await this.requireSuperAdmin(actorUserId);
    const value = await this.fees.setRate(rate);
    await this.audit(actorUserId, 'platform.fee_rate.updated', 'platform_fee_rate', {
      rate: value,
    });
    return { platformFeeRate: value };
  }

  private async requireReviewer(actorUserId: string) {
    const grants = await this.prisma.platformRoleGrant.findMany({
      where: { userId: actorUserId, roleKey: { in: [REVIEWER, SUPER_ADMIN] } },
      select: { roleKey: true },
    });
    if (!grants.length) throw new ForbiddenException('Platform reviewer permission is required.');
    return grants.map((grant) => grant.roleKey);
  }

  private async requireSuperAdmin(actorUserId: string) {
    const grant = await this.prisma.platformRoleGrant.findUnique({
      where: { userId_roleKey: { userId: actorUserId, roleKey: SUPER_ADMIN } },
      select: { id: true },
    });
    if (!grant) throw new ForbiddenException('Only a platform super administrator can manage platform access.');
  }

  private async audit(
    actorUserId: string,
    action: string,
    targetId: string,
    metadata: Prisma.InputJsonObject,
    targetType = 'platform_role_grant',
  ) {
    await this.prisma.auditEvent.create({ data: {
      actorUserId, scope: 'platform', action, targetType, targetId,
      outcome: 'success', occurredAt: new Date(), metadata,
    } });
  }

  async customers(
    actorUserId: string,
    query: { search?: string; estateId?: string; page?: number; pageSize?: number },
  ) {
    await this.requireSuperAdmin(actorUserId);
    const page = query.page ?? 1;
    const pageSize = Math.min(query.pageSize ?? 25, 100);
    const search = query.search?.trim();
    const where: Prisma.EstateMembershipWhereInput = {
      role: { in: ['RESIDENT', 'LANDLORD'] },
      ...(query.estateId ? { estateId: query.estateId } : {}),
      ...(search
        ? {
            OR: [
              { user: { displayName: { contains: search, mode: 'insensitive' } } },
              { user: { emailNormalized: { contains: search, mode: 'insensitive' } } },
              { estate: { name: { contains: search, mode: 'insensitive' } } },
            ],
          }
        : {}),
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.estateMembership.findMany({
        where,
        include: {
          user: { select: { id: true, displayName: true, emailNormalized: true, phone: true, status: true } },
          estate: { select: { id: true, name: true } },
        },
        orderBy: [{ estate: { name: 'asc' } }, { user: { displayName: 'asc' } }],
        skip: (page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.estateMembership.count({ where }),
    ]);
    const userIds = rows.map((row) => row.userId);
    const properties = userIds.length
      ? await this.prisma.propertyOccupancy.findMany({
          where: { residentId: { in: userIds }, status: 'ACTIVE' },
          include: { property: { select: { code: true, unitNumber: true } } },
        })
      : [];
    return {
      items: rows.map((row) => {
        const occupancy = properties.find((item) => item.residentId === row.userId);
        return {
          userId: row.userId,
          name: row.user.displayName,
          email: row.user.emailNormalized,
          phone: row.user.phone,
          accountStatus: row.user.status.toLowerCase(),
          membershipStatus: row.status.toLowerCase(),
          role: row.role.toLowerCase(),
          estateId: row.estate.id,
          estateName: row.estate.name,
          propertyCode: occupancy?.property.code ?? null,
          unitNumber: occupancy?.property.unitNumber ?? null,
        };
      }),
      total,
      page,
      pageSize,
    };
  }

  async customerDetail(actorUserId: string, userId: string) {
    await this.requireSuperAdmin(actorUserId);
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, displayName: true, emailNormalized: true, phone: true, status: true, createdAt: true },
    });
    if (!user) throw new NotFoundException('Customer not found.');
    const [
      memberships, occupancies, tenancies, ownerships, household, wallets,
      invoices, rentPayments, serviceOrders, visitorPasses, maintenance, verifications, notifications,
    ] = await this.prisma.$transaction([
      this.prisma.estateMembership.findMany({
        where: { userId }, include: { estate: { select: { id: true, name: true } } }, take: 50,
      }),
      this.prisma.propertyOccupancy.findMany({
        where: { residentId: userId },
        include: { property: { select: { id: true, code: true, unitNumber: true, propertyType: true } } },
        take: 50,
      }),
      this.prisma.estateTenancy.findMany({
        where: { tenantUserId: userId },
        include: { property: { select: { code: true, unitNumber: true } } },
        take: 50,
      }),
      this.prisma.estateOwnershipInterest.findMany({
        where: { ownerUserId: userId },
        include: { property: { select: { code: true, unitNumber: true } } },
        take: 50,
      }),
      this.prisma.householdMember.findMany({ where: { primaryUserId: userId }, take: 50 }),
      this.prisma.estateWallet.findMany({
        where: { userId },
        include: { estate: { select: { name: true } }, transactions: { orderBy: { createdAt: 'desc' }, take: 40 } },
        take: 20,
      }),
      this.prisma.estateInvoiceDraft.findMany({
        where: { payerUserId: userId }, include: { settlements: true },
        orderBy: { createdAt: 'desc' }, take: 50,
      }),
      this.prisma.rentPayment.findMany({ where: { paidBy: userId }, orderBy: { createdAt: 'desc' }, take: 50 }),
      this.prisma.estateServiceOrder.findMany({ where: { orderedBy: userId }, orderBy: { createdAt: 'desc' }, take: 50 }),
      this.prisma.estateVisitorPass.findMany({
        where: { hostUserId: userId }, include: { property: { select: { code: true, unitNumber: true } } },
        orderBy: { createdAt: 'desc' }, take: 50,
      }),
      this.prisma.estateMaintenanceRequest.findMany({
        where: { requesterUserId: userId }, include: { property: { select: { code: true, unitNumber: true } } },
        orderBy: { submittedAt: 'desc' }, take: 50,
      }),
      this.prisma.identityVerification.findMany({ where: { userId }, orderBy: { submittedAt: 'desc' }, take: 50 }),
      this.prisma.estateNotification.findMany({ where: { recipientUserId: userId }, orderBy: { createdAt: 'desc' }, take: 50 }),
    ]);
    const iso = (value: Date | null | undefined) => value?.toISOString() ?? null;
    const dec = (value: { toString(): string } | null | undefined) => value?.toString() ?? '0';
    return {
      customer: {
        userId: user.id,
        name: user.displayName,
        email: user.emailNormalized,
        phone: user.phone,
        accountStatus: user.status.toLowerCase(),
        joinedAt: iso(user.createdAt),
      },
      estates: memberships.map((item) => ({
        estateId: item.estate.id, estateName: item.estate.name,
        role: item.role.toLowerCase(), status: item.status.toLowerCase(),
      })),
      properties: occupancies.map((item) => ({
        propertyId: item.property.id,
        code: item.property.code,
        unitNumber: item.property.unitNumber,
        propertyType: item.property.propertyType,
        relationship: item.relationship,
        status: item.status.toLowerCase(),
      })),
      tenancies: tenancies.map((item) => ({
        id: item.id,
        property: [item.property.code, item.property.unitNumber].filter(Boolean).join(' · '),
        rent: `${item.currency} ${dec(item.rentAmount)}`,
        status: item.status.toLowerCase(),
        effectiveFrom: iso(item.effectiveFrom),
        effectiveTo: iso(item.effectiveTo),
      })),
      ownerships: ownerships.map((item) => ({
        id: item.id,
        property: [item.property.code, item.property.unitNumber].filter(Boolean).join(' · '),
        share: dec(item.ownershipShare),
        verificationStatus: item.verificationStatus.toLowerCase(),
      })),
      household: household.map((item) => ({
        id: item.id, name: item.fullName, relationship: item.relationship,
        memberType: item.memberType, status: item.status.toLowerCase(),
        phone: item.phone, email: item.email, financialAccess: item.financialAccess,
      })),
      wallets: wallets.map((wallet) => ({
        id: wallet.id, estateName: wallet.estate.name, currency: wallet.currency,
        status: wallet.status.toLowerCase(),
        transactions: wallet.transactions.map((tx) => ({
          id: tx.id, type: tx.type.toLowerCase(), amount: dec(tx.amount),
          currency: tx.currency, description: tx.description, reference: tx.reference,
          date: iso(tx.createdAt),
        })),
      })),
      invoices: invoices.map((invoice) => ({
        id: invoice.id,
        reference: invoice.invoiceNumber,
        status: invoice.status.toLowerCase(),
        amount: dec(invoice.total),
        currency: invoice.currency,
        balance: dec(invoice.total.sub(
          invoice.settlements.reduce((sum, row) => sum.add(row.amount), new Prisma.Decimal(0)),
        )),
        dueDate: iso(invoice.dueDate),
        receipts: invoice.settlements.map((row) => row.receiptNumber),
      })),
      rentPayments: rentPayments.map((item) => ({
        id: item.id, amount: dec(item.amount), currency: item.currency,
        reference: item.paymentReference, date: iso(item.createdAt),
      })),
      serviceOrders: serviceOrders.map((item) => ({
        id: item.id, amount: dec(item.amount), currency: item.currency,
        provider: item.provider, status: item.status.toLowerCase(),
        fulfilmentCode: item.fulfilmentCode, date: iso(item.createdAt),
      })),
      visitorPasses: visitorPasses.map((item) => ({
        id: item.id, visitorName: item.visitorDisplayName,
        property: [item.property.code, item.property.unitNumber].filter(Boolean).join(' · '),
        validUntil: iso(item.validUntil), revokedAt: iso(item.revokedAt),
        uses: item.useCount, useLimit: item.allowedUses,
      })),
      maintenance: maintenance.map((item) => ({
        id: item.id, reference: item.reference, category: item.category,
        priority: item.priority, status: item.status.toLowerCase(),
        description: item.description,
        property: [item.property.code, item.property.unitNumber].filter(Boolean).join(' · '),
        submittedAt: iso(item.submittedAt),
      })),
      identityVerifications: verifications.map((item) => ({
        id: item.id, method: item.method, provider: item.provider,
        level: item.level, status: item.status.toLowerCase(),
        submittedAt: iso(item.submittedAt), decisionReason: item.decisionReason,
      })),
      notifications: notifications.map((item) => ({
        id: item.id, title: item.title, message: item.message,
        type: item.type.toLowerCase(), createdAt: iso(item.createdAt), readAt: iso(item.readAt),
      })),
    };
  }

  async updateCustomer(
    actorUserId: string,
    userId: string,
    body: { displayName?: string; phone?: string; email?: string },
  ) {
    await this.requireSuperAdmin(actorUserId);
    const user = await this.prisma.user.findUnique({ where: { id: userId }, select: { id: true } });
    if (!user) throw new NotFoundException('Customer not found.');
    const emailNormalized = body.email?.trim().toLowerCase();
    if (emailNormalized) {
      const existing = await this.prisma.user.findFirst({
        where: { emailNormalized, id: { not: userId } }, select: { id: true },
      });
      if (existing) throw new ConflictException('That email is already used by another account.');
    }
    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: {
        ...(body.displayName ? { displayName: body.displayName.trim() } : {}),
        ...(body.phone !== undefined ? { phone: body.phone?.trim() || null } : {}),
        ...(emailNormalized ? { emailNormalized } : {}),
      },
      select: { id: true, displayName: true, emailNormalized: true, phone: true },
    });
    await this.audit(actorUserId, 'platform.customer.updated', userId, {
      email: updated.emailNormalized,
      displayName: updated.displayName,
    }, 'user');
    return {
      userId: updated.id,
      name: updated.displayName,
      email: updated.emailNormalized,
      phone: updated.phone,
    };
  }
}
