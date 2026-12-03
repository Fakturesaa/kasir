import { Body, Controller, Get, Post, Query, UseGuards } from '@nestjs/common';
import { AuthUser, CurrentUser, JwtAuthGuard } from '../common/auth';
import { StockAdjustmentDto, StockQueryDto } from './stock.dto';
import { StockService } from './stock.service';

@Controller('stock')
@UseGuards(JwtAuthGuard)
export class StockController {
  constructor(private readonly stock: StockService) {}

  @Get()
  list() {
    return this.stock.list();
  }

  @Get('low')
  lowStock() {
    return this.stock.lowStock();
  }

  @Post('adjustments')
  adjust(@Body() body: StockAdjustmentDto, @CurrentUser() user: AuthUser) {
    return this.stock.adjust(body, user);
  }

  @Get('logs')
  logs(@Query() query: StockQueryDto) {
    return this.stock.logs(query);
  }
}
