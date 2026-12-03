import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AuthUser, CurrentUser, JwtAuthGuard } from '../common/auth';
import { ProductDto, ProductQueryDto } from './products.dto';
import { ProductsService } from './products.service';

@Controller('products')
@UseGuards(JwtAuthGuard)
export class ProductsController {
  constructor(private readonly products: ProductsService) {}

  @Post()
  create(@Body() body: ProductDto, @CurrentUser() user: AuthUser) {
    return this.products.create(body, user);
  }

  @Get()
  list(@Query() query: ProductQueryDto) {
    return this.products.list(query);
  }

  @Get('barcode/:barcode')
  findByBarcode(@Param('barcode') barcode: string) {
    return this.products.findByBarcode(barcode);
  }

  @Get(':id')
  findById(@Param('id') id: string) {
    return this.products.findById(id);
  }

  @Patch(':id')
  update(@Param('id') id: string, @Body() body: ProductDto) {
    return this.products.update(id, body);
  }

  @Delete(':id')
  async remove(@Param('id') id: string) {
    await this.products.softDelete(id);
    return { message: 'Produk dinonaktifkan' };
  }
}
