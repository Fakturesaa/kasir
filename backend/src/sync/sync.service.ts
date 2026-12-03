import { BadRequestException, Injectable } from '@nestjs/common';
import { AuthUser } from '../common/auth';
import { PrismaService } from '../prisma/prisma.service';
import { ProductsService } from '../products/products.service';
import { StockService } from '../stock/stock.service';
import { TransactionsService } from '../transactions/transactions.service';
import { SyncPushDto } from './sync.dto';

@Injectable()
export class SyncService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly products: ProductsService,
    private readonly transactions: TransactionsService,
    private readonly stock: StockService,
  ) {}

  async push(input: SyncPushDto, user: AuthUser) {
    const applied = { products: [] as unknown[], transactions: [] as unknown[], stock_logs: [] as unknown[] };
    const rejected = { products: [] as unknown[], transactions: [] as unknown[], stock_logs: [] as unknown[] };

    for (const product of input.products ?? []) {
      try {
        applied.products.push(await this.products.syncApply(product));
      } catch (error) {
        rejected.products.push(this.rejection(product.id, error));
      }
    }

    for (const transaction of input.transactions ?? []) {
      if (
        !transaction.client_transaction_id &&
        !transaction.id &&
        !transaction.transaction_number
      ) {
        rejected.transactions.push({
          id: null,
          message:
            'client_transaction_id, id, atau transaction_number wajib untuk idempotensi',
        });
        continue;
      }
      try {
        const result = await this.transactions.create(
          {
            ...transaction,
            ...(input.device_id && !transaction.device_id
              ? { device_id: input.device_id }
              : {}),
          },
          user,
          true,
        );
        applied.transactions.push({
          id: result.id,
          transaction_number: result.transaction_number,
          idempotent_replay: 'idempotent_replay' in result,
        });
      } catch (error) {
        rejected.transactions.push(
          this.rejection(
            transaction.client_transaction_id ??
              transaction.id ??
              transaction.transaction_number!,
            error,
          ),
        );
      }
    }

    for (const log of input.stock_logs ?? []) {
      try {
        applied.stock_logs.push(await this.stock.applySyncedLog(log, user));
      } catch (error) {
        rejected.stock_logs.push(this.rejection(log.id, error));
      }
    }

    return {
      server_time: new Date().toISOString(),
      applied,
      rejected,
    };
  }

  async pull(sinceInput: string) {
    const since = new Date(sinceInput);
    if (!sinceInput || Number.isNaN(since.getTime())) {
      throw new BadRequestException('since harus berupa timestamp ISO-8601 yang valid');
    }
    const [products, transactions, transactionItems, stockLogs] =
      await Promise.all([
        this.prisma.product.findMany({
          where: { updatedAt: { gt: since } },
          orderBy: { updatedAt: 'asc' },
        }),
        this.prisma.transaction.findMany({
          where: { updatedAt: { gt: since } },
          include: { user: { select: { id: true, username: true, fullName: true } } },
          orderBy: { updatedAt: 'asc' },
        }),
        this.prisma.transactionItem.findMany({
          where: { updatedAt: { gt: since } },
          orderBy: { updatedAt: 'asc' },
        }),
        this.prisma.stockLog.findMany({
          where: { updatedAt: { gt: since } },
          orderBy: { updatedAt: 'asc' },
        }),
      ]);

    return {
      server_time: new Date().toISOString(),
      products: products.map((product) => ({
        id: product.id,
        barcode: product.barcode,
        name: product.name,
        price: Number(product.price),
        stock: Number(product.stock),
        unit: product.unit,
        category: product.category,
        cost_price: Number(product.costPrice),
        min_stock: Number(product.minStock),
        is_active: product.isActive,
        created_at: product.createdAt,
        updated_at: product.updatedAt,
        deleted_at: product.deletedAt,
      })),
      transactions: transactions.map((transaction) => ({
        id: transaction.id,
        transaction_number: transaction.transactionNumber,
        client_transaction_id: transaction.clientTransactionId,
        user_id: transaction.userId,
        cashier: {
          id: transaction.user.id,
          username: transaction.user.username,
          full_name: transaction.user.fullName,
        },
        total: Number(transaction.total),
        payment_amount: Number(transaction.paymentAmount),
        change_amount: Number(transaction.changeAmount),
        payment_method: transaction.paymentMethod,
        note: transaction.note,
        client_id: transaction.clientId,
        device_id: transaction.deviceId,
        created_at: transaction.createdAt,
        updated_at: transaction.updatedAt,
        deleted_at: transaction.deletedAt,
      })),
      transaction_items: transactionItems.map((item) => ({
        id: item.id,
        transaction_id: item.transactionId,
        product_id: item.productId,
        product_name: item.productName,
        barcode: item.barcode,
        quantity: Number(item.quantity),
        unit_price: Number(item.unitPrice),
        subtotal: Number(item.subtotal),
        created_at: item.createdAt,
        updated_at: item.updatedAt,
        deleted_at: item.deletedAt,
      })),
      stock_logs: stockLogs.map((log) => ({
        id: log.id,
        external_id: log.externalId,
        product_id: log.productId,
        user_id: log.userId,
        change_type: log.changeType,
        quantity_change: Number(log.quantityChange),
        previous_stock: Number(log.previousStock),
        new_stock: Number(log.newStock),
        reference_id: log.referenceId,
        note: log.note,
        created_at: log.createdAt,
        updated_at: log.updatedAt,
        deleted_at: log.deletedAt,
      })),
    };
  }

  private rejection(id: string, error: unknown) {
    return {
      id,
      message: error instanceof Error ? error.message : 'Perubahan tidak dapat diterapkan',
    };
  }
}
