import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuthUser } from '../common/auth';
import { PrismaService } from '../prisma/prisma.service';
import { StockAdjustmentDto, StockQueryDto } from './stock.dto';

@Injectable()
export class StockService {
  constructor(private readonly prisma: PrismaService) {}

  async list() {
    const products = await this.prisma.product.findMany({
      where: { isActive: true, deletedAt: null },
      orderBy: { name: 'asc' },
    });
    return products.map((product) => ({
      product_id: product.id,
      barcode: product.barcode,
      name: product.name,
      stock: Number(product.stock),
      min_stock: Number(product.minStock),
      unit: product.unit,
      is_low_stock: product.stock.lte(product.minStock),
    }));
  }

  async lowStock() {
    return (await this.list()).filter((product) => product.is_low_stock);
  }

  async adjust(input: StockAdjustmentDto, user: AuthUser) {
    return this.prisma.$transaction(
      async (tx) => {
        const product = await tx.product.findFirst({
          where: { id: input.product_id, deletedAt: null },
        });
        if (!product) throw new NotFoundException('Produk tidak ditemukan');

        const previous = product.stock;
        const amount = new Prisma.Decimal(input.quantity);
        const delta =
          input.change_type === 'in'
            ? amount
            : input.change_type === 'out'
              ? amount.negated()
              : amount.minus(previous);
        if (delta.isZero()) {
          throw new BadRequestException(
            'Penyesuaian stok harus mengubah jumlah stok',
          );
        }
        if (input.change_type === 'out' && previous.lt(amount)) {
          throw new BadRequestException('Stok tidak mencukupi');
        }

        const changed = await tx.product.updateMany({
          where: { id: product.id, stock: previous },
          data: { stock: { increment: delta } },
        });
        if (changed.count !== 1) {
          throw new ConflictException('Stok berubah bersamaan; ulangi penyesuaian');
        }

        const newStock = previous.plus(delta);
        const log = await tx.stockLog.create({
          data: {
            productId: product.id,
            userId: user.id,
            changeType: input.change_type,
            quantityChange: delta,
            previousStock: previous,
            newStock,
            referenceId: input.reference_id,
            note: input.note,
          },
        });
        return this.serializeLog(log);
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  }

  async logs(query: StockQueryDto) {
    const page = Math.max(1, Math.floor(query.page ?? 1));
    const pageSize = Math.min(100, Math.max(1, Math.floor(query.page_size ?? 25)));
    const where: Prisma.StockLogWhereInput = {
      deletedAt: null,
      ...(query.product_id ? { productId: query.product_id } : {}),
    };
    const [logs, total] = await this.prisma.$transaction([
      this.prisma.stockLog.findMany({
        where,
        include: { product: { select: { name: true, barcode: true } } },
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.stockLog.count({ where }),
    ]);
    return {
      data: logs.map((log) => ({
        ...this.serializeLog(log),
        product_name: log.product.name,
        barcode: log.product.barcode,
      })),
      meta: { page, page_size: pageSize, total, total_pages: Math.ceil(total / pageSize) },
    };
  }

  async applySyncedLog(input: {
    id: string;
    product_id: string;
    change_type: 'in' | 'out' | 'adjustment';
    quantity_change: number;
    note?: string;
    reference_id?: string;
    created_at?: Date;
  }, user: AuthUser) {
    return this.prisma.$transaction(
      async (tx) => {
        const existing = await tx.stockLog.findFirst({
          where: { OR: [{ id: input.id }, { externalId: input.id }] },
        });
        if (existing) return { id: input.id, applied: false, conflict: 'already_applied' };

        const delta = new Prisma.Decimal(input.quantity_change);
        if (delta.isZero()) {
          throw new BadRequestException('quantity_change tidak boleh nol');
        }
        if (input.change_type === 'in' && delta.isNegative()) {
          throw new BadRequestException('Mutasi in harus memiliki quantity_change positif');
        }
        if (input.change_type === 'out' && !delta.isNegative()) {
          throw new BadRequestException('Mutasi out harus memiliki quantity_change negatif');
        }
        const product = await tx.product.findFirst({
          where: { id: input.product_id, deletedAt: null },
        });
        if (!product) throw new NotFoundException('Produk tidak ditemukan');
        const previous = product.stock;
        const nextStock = previous.plus(delta);
        if (nextStock.isNegative()) throw new BadRequestException('Stok tidak mencukupi');

        const changed = await tx.product.updateMany({
          where: { id: product.id, stock: previous },
          data: { stock: { increment: delta } },
        });
        if (changed.count !== 1) {
          throw new ConflictException('Stok berubah bersamaan; ulangi sinkronisasi');
        }
        const log = await tx.stockLog.create({
          data: {
            externalId: input.id,
            productId: product.id,
            userId: user.id,
            changeType: input.change_type,
            quantityChange: delta,
            previousStock: previous,
            newStock: nextStock,
            referenceId: input.reference_id,
            note: input.note,
            ...(input.created_at ? { createdAt: input.created_at } : {}),
          },
        });
        return { id: log.externalId, applied: true };
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  }

  private serializeLog(log: {
    id: string;
    productId: string;
    userId: string | null;
    changeType: string;
    quantityChange: Prisma.Decimal;
    previousStock: Prisma.Decimal;
    newStock: Prisma.Decimal;
    referenceId: string | null;
    note: string | null;
    createdAt: Date;
    updatedAt: Date;
    deletedAt: Date | null;
  }) {
    return {
      id: log.id,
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
    };
  }
}
