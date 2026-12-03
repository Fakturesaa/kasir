import {
  Controller,
  Get,
  Query,
  Res,
  UseGuards,
  BadRequestException,
} from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Response } from 'express';
import { JwtAuthGuard, Roles, RolesGuard } from '../common/auth';
import { ExportService } from './export.service';

@Controller('export')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(UserRole.ADMIN)
export class ExportController {
  constructor(private readonly exportService: ExportService) {}

  @Get()
  async export(
    @Query('from') fromInput: string | undefined,
    @Query('to') toInput: string | undefined,
    @Query('format') format: string | undefined,
    @Res() response: Response,
  ) {
    const from = fromInput ? new Date(fromInput) : undefined;
    const to = toInput ? new Date(toInput) : undefined;
    if (
      (from && Number.isNaN(from.getTime())) ||
      (to && Number.isNaN(to.getTime()))
    ) {
      throw new BadRequestException('Rentang tanggal harus ISO-8601 yang valid');
    }
    const result = await this.exportService.data(from, to);
    if (format === 'csv') {
      const rows = [
        ['transaction_number', 'created_at', 'cashier', 'product', 'barcode', 'quantity', 'unit_price', 'subtotal'],
        ...result.transactions.flatMap((transaction) =>
          transaction.items.map((item) => [
            transaction.transaction_number,
            transaction.created_at.toISOString(),
            transaction.cashier,
            item.product_name,
            item.barcode,
            String(item.quantity),
            String(item.unit_price),
            String(item.subtotal),
          ]),
        ),
      ];
      const csv = rows.map((row) => row.map(escapeCsv).join(',')).join('\r\n');
      response
        .status(200)
        .type('text/csv')
        .setHeader('Content-Disposition', 'attachment; filename="jte-mart-export.csv"')
        .send(csv);
      return;
    }
    response.status(200).json({
      success: true,
      message: 'Export berhasil',
      data: result,
      meta: {},
    });
  }
}

function escapeCsv(value: string): string {
  return `"${value.replaceAll('"', '""')}"`;
}
