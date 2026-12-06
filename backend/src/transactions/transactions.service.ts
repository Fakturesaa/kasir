import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, Transaction } from '@prisma/client';
import { randomInt } from 'crypto';
import { AuthUser } from '../common/auth';
import { PrismaService } from '../prisma/prisma.service';
import { CreateTransactionDto, TransactionQueryDto } from './transactions.dto';

@Injectable()
export class TransactionsService {
  constructor(private readonly prisma: PrismaService) {}

  async create(
    input: CreateTransactionDto,
    user: AuthUser,
    fromSync = false,
  ) {
    const clientId = input.client_transaction_id ?? (fromSync ? input.id : undefined);
    if (clientId) {
      const previous = await this.findByClientId(clientId);
      if (previous) return { ...previous, idempotent_replay: true };
    }
    if (fromSync && input.transaction_number) {
      const previous = await this.findByTransactionNumber(input.transaction_number);
      if (previous) return { ...previous, idempotent_replay: true };
    }

    for (let attempt = 0; attempt < 5; attempt += 1) {
      try {
        return await this.createAtomic(input, user, fromSync);
      } catch (error) {
        if (this.isSerializationConflict(error)) {
          if (attempt < 4) continue;
          throw new ConflictException(
            'Transaksi bertabrakan dengan perubahan stok lain; silakan ulangi',
          );
        }
        if (this.isUniqueViolation(error)) {
          if (clientId) {
            const previous = await this.findByClientId(clientId);
            if (previous) return { ...previous, idempotent_replay: true };
          }
          if (fromSync && input.transaction_number) {
            const previous = await this.findByTransactionNumber(
              input.transaction_number,
            );
            if (previous) return { ...previous, idempotent_replay: true };
          }
          if (attempt < 4) continue;
          throw new ConflictException('Nomor transaksi berbenturan; silakan ulangi');
        }
        throw error;
      }
    }
    throw new ConflictException('Transaksi tidak dapat dibuat');
  }

  async list(query: TransactionQueryDto) {
    const page = Math.max(1, Math.floor(query.page ?? 1));
    const pageSize = Math.min(100, Math.max(1, Math.floor(query.page_size ?? 25)));
    if (query.from && query.to && query.from > query.to) {
      throw new BadRequestException('from harus lebih awal dari to');
    }
    const where: Prisma.TransactionWhereInput = {
      deletedAt: null,
      ...(query.user_id ? { userId: query.user_id } : {}),
      ...(query.from || query.to
        ? {
            createdAt: {
              ...(query.from ? { gte: query.from } : {}),
              ...(query.to ? { lte: query.to } : {}),
            },
          }
        : {}),
      ...(query.search
        ? {
            transactionNumber: {
              contains: query.search,
              mode: 'insensitive',
            },
          }
        : {}),
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.transaction.findMany({
        where,
        include: { user: { select: { id: true, username: true, fullName: true } } },
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.transaction.count({ where }),
    ]);
    return {
      data: rows.map((row) => this.serializeHeader(row)),
      meta: {
        page,
        page_size: pageSize,
        total,
        total_pages: Math.ceil(total / pageSize),
      },
    };
  }

  async detail(id: string) {
    const transaction = await this.prisma.transaction.findFirst({
      where: { OR: [{ id }, { transactionNumber: id }], deletedAt: null },
      include: {
        user: { select: { id: true, username: true, fullName: true } },
        items: { orderBy: { createdAt: 'asc' } },
      },
    });
    if (!transaction) throw new NotFoundException('Transaksi tidak ditemukan');
    return {
      ...this.serializeHeader(transaction),
      items: transaction.items.map((item) => ({
        id: item.id,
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
    };
  }

  async todaySummary() {
    const now = new Date();
    const start = new Date(now);
    start.setHours(0, 0, 0, 0);
    const end = new Date(start);
    end.setDate(end.getDate() + 1);
    const where = {
      createdAt: { gte: start, lt: end },
      deletedAt: null,
    };
    const [count, totals, items] = await Promise.all([
      this.prisma.transaction.count({ where }),
      this.prisma.transaction.aggregate({ where, _sum: { total: true } }),
      this.prisma.transactionItem.aggregate({
        where: { transaction: where },
        _sum: { quantity: true },
      }),
    ]);
    return {
      date: start.toISOString().slice(0, 10),
      total_transactions: count,
      total_items: Number(items._sum.quantity ?? 0),
      total_sales: Number(totals._sum.total ?? 0),
    };
  }

  private async createAtomic(
    input: CreateTransactionDto,
    user: AuthUser,
    fromSync: boolean,
  ) {
    return this.prisma.$transaction(
      async (tx) => {
        const clientId =
          input.client_transaction_id ?? (fromSync ? input.id : undefined);
        const suppliedNumber = input.transaction_number;
        const transactionNumber =
          fromSync &&
          suppliedNumber &&
          /^JTE-\d{8}-\d{6}-\d{4}$/.test(suppliedNumber)
            ? suppliedNumber
            : this.makeTransactionNumber();
        const now = new Date();
        const createdAt = fromSync && input.created_at ? input.created_at : now;
        const itemRows: Array<{
          productId: string;
          productName: string;
          barcode: string;
          quantity: Prisma.Decimal;
          unitPrice: Prisma.Decimal;
          subtotal: Prisma.Decimal;
        }> = [];
        let total = new Prisma.Decimal(0);

        for (const item of input.items) {
          if (!item.product_id && !item.barcode) {
            throw new BadRequestException('Setiap item memerlukan product_id atau barcode');
          }
          const product = await tx.product.findFirst({
            where: {
              ...(item.product_id ? { id: item.product_id } : { barcode: item.barcode }),
              deletedAt: null,
            },
          });
          if (!product || (!fromSync && !product.isActive)) {
            throw new NotFoundException(
              `Produk ${item.barcode ?? item.product_id} tidak tersedia`,
            );
          }

          const quantity = new Prisma.Decimal(item.quantity);
          if (!quantity.isFinite() || quantity.lte(0)) {
            throw new BadRequestException('Kuantitas item harus bernilai positif');
          }
          const unitPrice =
            fromSync && item.unit_price !== undefined
              ? new Prisma.Decimal(item.unit_price)
              : product.price;
          if (!unitPrice.isFinite() || unitPrice.isNegative()) {
            throw new BadRequestException('Harga item tidak valid');
          }
          const subtotal = unitPrice.mul(quantity).toDecimalPlaces(2);
          const previousStock = product.stock;
          const changed = await tx.product.updateMany({
            where: {
              id: product.id,
              stock: { equals: previousStock, gte: quantity },
            },
            data: { stock: { decrement: quantity } },
          });
          if (changed.count !== 1) {
            const current = await tx.product.findUnique({ where: { id: product.id } });
            if (!current || current.stock.lt(quantity)) {
              throw new BadRequestException(`Stok tidak mencukupi untuk ${product.name}`);
            }
            throw new ConflictException(
              `Stok ${product.name} berubah bersamaan; ulangi transaksi`,
            );
          }
          const newStock = previousStock.minus(quantity);
          itemRows.push({
            productId: product.id,
            productName: fromSync && item.product_name ? item.product_name : product.name,
            barcode: product.barcode,
            quantity,
            unitPrice,
            subtotal,
          });
          total = total.plus(subtotal);
          await tx.stockLog.create({
            data: {
              productId: product.id,
              userId: user.id,
              changeType: 'sale',
              quantityChange: quantity.negated(),
              previousStock,
              newStock,
              referenceId: clientId ?? transactionNumber,
              note: 'Penjualan',
              createdAt,
            },
          });
        }

        total = total.toDecimalPlaces(2);
        const paymentAmount = new Prisma.Decimal(input.payment_amount);
        if (!paymentAmount.isFinite() || paymentAmount.isNegative()) {
          throw new BadRequestException('Jumlah pembayaran tidak valid');
        }
        if (paymentAmount.lt(total)) {
          throw new BadRequestException('Jumlah pembayaran kurang dari total transaksi');
        }
        const transaction = await tx.transaction.create({
          data: {
            transactionNumber,
            clientTransactionId: clientId,
            userId: user.id,
            total,
            paymentAmount,
            changeAmount: paymentAmount.minus(total).toDecimalPlaces(2),
            paymentMethod: input.payment_method,
            note: input.note,
            clientId: input.client_id,
            deviceId: input.device_id,
            createdAt,
            items: {
              create: itemRows,
            },
          },
        });
        await tx.stockLog.updateMany({
          where: {
            referenceId: clientId ?? transactionNumber,
            createdAt,
            changeType: 'sale',
          },
          data: { referenceId: transaction.id },
        });
        return this.loadTransaction(tx, transaction.id);
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  }

  private async loadTransaction(
    tx: Prisma.TransactionClient,
    id: string,
  ) {
    const row = await tx.transaction.findUniqueOrThrow({
      where: { id },
      include: {
        user: { select: { id: true, username: true, fullName: true } },
        items: true,
      },
    });
    return {
      ...this.serializeHeader(row),
      items: row.items.map((item) => ({
        id: item.id,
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
    };
  }

  private async findByClientId(clientId: string) {
    const existing = await this.prisma.transaction.findUnique({
      where: { clientTransactionId: clientId },
    });
    return existing ? this.detail(existing.id) : null;
  }

  private async findByTransactionNumber(transactionNumber: string) {
    const existing = await this.prisma.transaction.findUnique({
      where: { transactionNumber },
    });
    return existing ? this.detail(existing.id) : null;
  }

  private serializeHeader(transaction: Transaction & {
    user?: { id: string; username: string; fullName: string };
  }) {
    return {
      id: transaction.id,
      transaction_number: transaction.transactionNumber,
      client_transaction_id: transaction.clientTransactionId,
      user_id: transaction.userId,
      cashier: transaction.user
        ? {
            id: transaction.user.id,
            username: transaction.user.username,
            full_name: transaction.user.fullName,
          }
        : undefined,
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
    };
  }

  private makeTransactionNumber(): string {
    const now = new Date();
    const part = (value: number) => String(value).padStart(2, '0');
    const date = `${now.getFullYear()}${part(now.getMonth() + 1)}${part(now.getDate())}`;
    const time = `${part(now.getHours())}${part(now.getMinutes())}${part(now.getSeconds())}`;
    return `JTE-${date}-${time}-${String(randomInt(0, 10_000)).padStart(4, '0')}`;
  }

  private isUniqueViolation(error: unknown): boolean {
    return (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      (error as { code?: string }).code === 'P2002'
    );
  }

  private isSerializationConflict(error: unknown): boolean {
    return (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      (error as { code?: string }).code === 'P2034'
    );
  }
}
