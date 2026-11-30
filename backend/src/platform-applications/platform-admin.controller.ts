import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthenticatedRequest } from '../auth/access-token.guard.js';
import {
  PlatformCustomerQueryDto,
  PlatformCustomerUpdateDto,
  PlatformEstateQueryDto,
  PlatformFeeRateDto,
  PlatformTeamRoleDto,
} from './platform-admin.dto.js';
import { PlatformAdminService } from './platform-admin.service.js';

@Controller('platform/admin')
@UseGuards(AccessTokenGuard)
export class PlatformAdminController {
  constructor(private readonly admin: PlatformAdminService) {}

  @Get('team')
  team(@Req() req: AuthenticatedRequest) {
    return this.admin.team(req.actor.userId);
  }

  @Get('team/candidates')
  candidates(@Req() req: AuthenticatedRequest, @Query('search') search?: string) {
    return this.admin.candidateUsers(req.actor.userId, search ?? '');
  }

  @Post('team/roles')
  grant(@Req() req: AuthenticatedRequest, @Body() body: PlatformTeamRoleDto) {
    return this.admin.grantRole(req.actor.userId, body.userId, body.roleKey);
  }

  @Delete('team/roles/:userId/:roleKey')
  revoke(@Req() req: AuthenticatedRequest,
    @Param('userId', ParseUUIDPipe) userId: string,
    @Param('roleKey') roleKey: string) {
    return this.admin.revokeRole(req.actor.userId, userId, roleKey);
  }

  @Get('estates')
  estates(@Req() req: AuthenticatedRequest, @Query() query: PlatformEstateQueryDto) {
    return this.admin.estates(req.actor.userId, query);
  }

  @Get('customers')
  customers(@Req() req: AuthenticatedRequest, @Query() query: PlatformCustomerQueryDto) {
    return this.admin.customers(req.actor.userId, query);
  }

  @Get('customers/:userId')
  customerDetail(@Req() req: AuthenticatedRequest,
    @Param('userId', ParseUUIDPipe) userId: string) {
    return this.admin.customerDetail(req.actor.userId, userId);
  }

  @Patch('customers/:userId')
  updateCustomer(@Req() req: AuthenticatedRequest,
    @Param('userId', ParseUUIDPipe) userId: string,
    @Body() body: PlatformCustomerUpdateDto) {
    return this.admin.updateCustomer(req.actor.userId, userId, body);
  }

  @Get('settings/fees')
  feeSettings(@Req() req: AuthenticatedRequest) {
    return this.admin.feeSettings(req.actor.userId);
  }

  @Patch('settings/fees')
  updateFeeSettings(@Req() req: AuthenticatedRequest, @Body() body: PlatformFeeRateDto) {
    return this.admin.updateFeeSettings(req.actor.userId, body.rate);
  }
}
