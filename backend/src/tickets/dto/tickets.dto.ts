import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { TicketCategory, TicketStatus } from '@prisma/client';
import {
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { CursorPageQueryDto } from '../../common/pagination';

export class CreateTicketDto {
  @ApiProperty({ enum: TicketCategory, example: TicketCategory.MAINTENANCE })
  @IsEnum(TicketCategory)
  category!: TicketCategory;

  @ApiProperty({ example: 'Leaking faucet in the bathroom' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  title!: string;

  @ApiProperty({
    example: 'The cold-water faucet drips constantly since Monday.',
  })
  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  description!: string;
}

export class UpdateTicketStatusDto {
  @ApiProperty({ enum: TicketStatus, example: TicketStatus.IN_PROGRESS })
  @IsEnum(TicketStatus)
  status!: TicketStatus;
}

export class AddCommentDto {
  @ApiProperty({ example: 'Plumber is scheduled for Saturday morning.' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  body!: string;
}

export class ListTicketsQueryDto extends CursorPageQueryDto {
  @ApiProperty({ required: false, enum: TicketStatus })
  @IsOptional()
  @IsEnum(TicketStatus)
  status?: TicketStatus;
}

export class ListOwnerTicketsQueryDto extends ListTicketsQueryDto {
  @ApiPropertyOptional({
    description: "Only tickets in this house (scoped to the caller's houses).",
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}
