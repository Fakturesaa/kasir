import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser } from '../common/auth';
import { ProductDto, ProductQueryDto } from './products.dto';

type ProductWriteData = {
  barcode?: string;
  name?: string;
  price?: number;
  stock?: number;
  unit?: string;
  category?: string | null;
  costPrice?: number;
  minStock?: number;
  isActive?: boolean;
  createdAt?: Date;
  updatedAt?: Date;
  deletedAt?: Date | null;
};

@Injectable()
export class ProductsService {
  constructor(private readonly prisma: PrismaService) {}

  async create(input: ProductDto, user: AuthUser) {
    this.requireCreateFields(input);
    try {
      return await this.prisma.$transaction(async (tx) => {
        const product = await tx.product.create({
          data: {
            ...this.toData(input),
            barcode: input.barcode!.trim(),
            name: input.name!.trim(),
            price: input.price!,
          },
        });
        if (product.stock.gt(0)) {
          await tx.stockLog.create({
            data: {
              productId: product.id,
              userId: user.id,
              changeType: 'adjustment',
              quantityChange: product.stock,
              previousStock: 0,
              newStock: product.stock,
              note: 'Stok awal produk',
            },
          });
        }
        return this.serialize(product);
      });
    } catch (error) {
      if (this.isUniqueViolation(error)) {
        throw new ConflictException('Barcode sudah digunakan');
      }
      throw error;
    }
  }

  async list(query: ProductQueryDto) {
    const page = Math.max(1, Math.floor(query.page ?? 1));
    const pageSize = Math.min(100, Math.max(1, Math.floor(query.page_size ?? 25)));
    const where: Prisma.ProductWhereInput = {
      deletedAt: null,
      ...(query.category ? { category: query.category } : {}),
      ...(query.is_active !== undefined
        ? { isActive: query.is_active === 'true' }
        : {}),
      ...(query.q
        ? {
            OR: [
              { name: { contains: query.q, mode: 'insensitive' } },
              { barcode: { contains: query.q, mode: 'insensitive' } },
              { category: { contains: query.q, mode: 'insensitive' } },
            ],
          }
        : {}),
    };
    const [products, total] = await this.prisma.$transaction([
      this.prisma.product.findMany({
        where,
        orderBy: { name: 'asc' },
        skip: (page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.product.count({ where }),
    ]);
    return {
      data: products.map((product) => this.serialize(product)),
      meta: { page, page_size: pageSize, total, total_pages: Math.ceil(total / pageSize) },
    };
  }

  async findByBarcode(barcode: string) {
    const product = await this.prisma.product.findFirst({
      where: { barcode, isActive: true, deletedAt: null },
    });
    if (!product) throw new NotFoundException('Produk tidak ditemukan');
    return this.serialize(product);
  }

  async findById(id: string) {
    const product = await this.prisma.product.findFirst({
      where: { id, deletedAt: null },
    });
    if (!product) throw new NotFoundException('Produk tidak ditemukan');
    return this.serialize(product);
  }

  async update(id: string, input: ProductDto) {
    const current = await this.prisma.product.findFirst({
      where: { id, deletedAt: null },
    });
    if (!current) throw new NotFoundException('Produk tidak ditemukan');
    this.requireWriteFields(input);
    if (input.stock !== undefined) {
      throw new BadRequestException(
        'Stok hanya dapat diubah melalui endpoint penyesuaian stok',
      );
    }
    try {
      const {
        updatedAt: _updatedAt,
        createdAt: _createdAt,
        deletedAt: _deletedAt,
        ...data
      } = this.toData(input);
      return this.serialize(
        await this.prisma.product.update({ where: { id }, data }),
      );
    } catch (error) {
      if (this.isUniqueViolation(error)) {
        throw new ConflictException('Barcode sudah digunakan');
      }
      throw error;
    }
  }

  async softDelete(id: string): Promise<void> {
    const result = await this.prisma.product.updateMany({
      where: { id, deletedAt: null },
      data: { isActive: false, deletedAt: new Date() },
    });
    if (result.count === 0) throw new NotFoundException('Produk tidak ditemukan');
  }

  async syncApply(input: ProductDto & { id: string }) {
    const clientUpdatedAt = input.updated_at ?? new Date(0);
    const current = await this.prisma.product.findUnique({
      where: { id: input.id },
    });
    if (current && current.updatedAt >= clientUpdatedAt) {
      return { id: input.id, applied: false, conflict: 'server_wins' };
    }

    this.requireCreateFields(input);
    const {
      stock: _stock,
      updatedAt: _updatedAt,
      createdAt: _createdAt,
      ...data
    } = this.toData(input);
    if (current) {
      const updated = await this.prisma.product.update({
        where: { id: input.id },
        data: { ...data, updatedAt: clientUpdatedAt },
      });
      return { id: updated.id, applied: true };
    }
    const created = await this.prisma.product.create({
      data: {
        id: input.id,
        ...data,
        barcode: input.barcode!.trim(),
        name: input.name!.trim(),
        price: input.price!,
        stock: 0,
        updatedAt: clientUpdatedAt,
      },
    });
    return { id: created.id, applied: true };
  }

  private toData(input: ProductDto): ProductWriteData {
    return {
      ...(input.barcode !== undefined ? { barcode: input.barcode.trim() } : {}),
      ...(input.name !== undefined ? { name: input.name.trim() } : {}),
      ...(input.price !== undefined ? { price: input.price } : {}),
      ...(input.stock !== undefined ? { stock: input.stock } : {}),
      ...(input.unit !== undefined ? { unit: input.unit.trim() } : {}),
      ...(input.category !== undefined ? { category: input.category?.trim() || null } : {}),
      ...(input.cost_price !== undefined ? { costPrice: input.cost_price } : {}),
      ...(input.min_stock !== undefined ? { minStock: input.min_stock } : {}),
      ...(input.is_active !== undefined
        ? {
            isActive: input.is_active,
            deletedAt: input.is_active ? null : new Date(),
          }
        : {}),
      ...(input.created_at ? { createdAt: input.created_at } : {}),
      ...(input.deleted_at !== undefined ? { deletedAt: input.deleted_at } : {}),
      ...(input.updated_at ? { updatedAt: input.updated_at } : {}),
    };
  }

  private requireCreateFields(input: ProductDto): void {
    this.requireWriteFields(input);
    if (!input.barcode?.trim() || !input.name?.trim() || input.price === undefined) {
      throw new ConflictException('barcode, name, dan price wajib diisi');
    }
  }

  private requireWriteFields(input: ProductDto): void {
    if (input.barcode !== undefined && !input.barcode.trim()) {
      throw new BadRequestException('Barcode tidak boleh kosong');
    }
    if (input.name !== undefined && !input.name.trim()) {
      throw new BadRequestException('Nama produk tidak boleh kosong');
    }
    for (const [label, value] of [
      ['price', input.price],
      ['stock', input.stock],
      ['cost_price', input.cost_price],
      ['min_stock', input.min_stock],
    ] as const) {
      if (value !== undefined && (!Number.isFinite(value) || value < 0)) {
        throw new BadRequestException(`${label} harus berupa angka non-negatif`);
      }
    }
  }

  private serialize(product: {
    id: string;
    barcode: string;
    name: string;
    price: Prisma.Decimal;
    stock: Prisma.Decimal;
    unit: string;
    category: string | null;
    costPrice: Prisma.Decimal;
    minStock: Prisma.Decimal;
    isActive: boolean;
    createdAt: Date;
    updatedAt: Date;
    deletedAt: Date | null;
  }) {
    return {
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
    };
  }

  private isUniqueViolation(error: unknown): boolean {
    return (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      (error as { code?: string }).code === 'P2002'
    );
  }
}
