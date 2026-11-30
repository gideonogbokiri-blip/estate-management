import { Type } from 'class-transformer';
import { IsDecimal, IsIn, IsInt, IsOptional, IsString, IsUUID, Max, MaxLength, Min, MinLength } from 'class-validator';

export class PlatformTeamRoleDto {
  @IsUUID('4') userId!: string;
  @IsIn(['platform_super_admin', 'platform_application_reviewer']) roleKey!: string;
}

export class PlatformCustomerQueryDto {
  @IsOptional() @MaxLength(120) search?: string;
  @IsOptional() @IsUUID('4') estateId?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) page = 1;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(100) pageSize = 25;
}

export class PlatformCustomerUpdateDto {
  @IsString() @MinLength(2) @MaxLength(200) displayName!: string;
  @IsOptional() @MaxLength(50) phone?: string;
  @IsOptional() @MaxLength(254) email?: string;
}

export class PlatformFeeRateDto {
  @IsDecimal()
  @MaxLength(10)
  rate!: string;
}

export class PlatformEstateQueryDto {
  @IsOptional() @MaxLength(120) search?: string;
  @IsOptional() @IsIn(['ACTIVE', 'SUSPENDED', 'DEACTIVATED']) status?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) page = 1;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(100) pageSize = 25;
}
