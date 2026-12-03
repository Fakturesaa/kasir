import { Module } from '@nestjs/common';
import { ProductsModule } from '../products/products.module';
import { StockModule } from '../stock/stock.module';
import { TransactionsModule } from '../transactions/transactions.module';
import { SyncController } from './sync.controller';
import { SyncService } from './sync.service';

@Module({
  imports: [ProductsModule, StockModule, TransactionsModule],
  controllers: [SyncController],
  providers: [SyncService],
})
export class SyncModule {}
