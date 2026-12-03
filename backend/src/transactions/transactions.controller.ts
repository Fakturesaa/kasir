import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AuthUser, CurrentUser, JwtAuthGuard } from '../common/auth';
import { CreateTransactionDto, TransactionQueryDto } from './transactions.dto';
import { TransactionsService } from './transactions.service';

@Controller('transactions')
@UseGuards(JwtAuthGuard)
export class TransactionsController {
  constructor(private readonly transactions: TransactionsService) {}

  @Post()
  create(@Body() body: CreateTransactionDto, @CurrentUser() user: AuthUser) {
    return this.transactions.create(body, user);
  }

  @Get('summary/today')
  todaySummary() {
    return this.transactions.todaySummary();
  }

  @Get()
  list(@Query() query: TransactionQueryDto) {
    return this.transactions.list(query);
  }

  @Get(':id')
  detail(@Param('id') id: string) {
    return this.transactions.detail(id);
  }
}
