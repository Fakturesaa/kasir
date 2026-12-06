import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  ValidateNested,
} from 'class-validator';
import { ProductDto } from '../products/products.dto';
import { CreateTransactionDto } from '../transactions/transactions.dto';

export class SyncProductDto extends ProductDto {
  @IsString()
  id!: string;
}

export class SyncStockLogDto {
  @IsString()
  id!: string;

  @IsString()
  product_id!: string;

  @IsIn(['in', 'out', 'adjustment'])
  change_type!: 'in' | 'out' | 'adjustment';

  @Type(() => Number)
  @IsNumber({ allowNaN: false, allowInfinity: false, maxDecimalPlaces: 3 })
  quantity_change!: number;

  @IsOptional()
  @IsString()
  note?: string;

  @IsOptional()
  @IsString()
  reference_id?: string;

  @IsOptional()
  @Type(() => Date)
  created_at?: Date;
}

export class SyncPushDto {
  @IsOptional()
  @IsString()
  device_id?: string;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @ValidateNested({ each: true })
  @Type(() => SyncProductDto)
  products?: SyncProductDto[];

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => CreateTransactionDto)
  transactions?: CreateTransactionDto[];

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(500)
  @ValidateNested({ each: true })
  @Type(() => SyncStockLogDto)
  stock_logs?: SyncStockLogDto[];
}
