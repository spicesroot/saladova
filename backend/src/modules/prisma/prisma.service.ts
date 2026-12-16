import { Injectable, OnModuleInit, OnModuleDestroy } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

const globalForPrisma = globalThis as unknown as {
  __saladovaPrismaConnected?: boolean;
};

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit, OnModuleDestroy {
  async onModuleInit() {
    if (!globalForPrisma.__saladovaPrismaConnected) {
      await this.$connect();
      globalForPrisma.__saladovaPrismaConnected = true;
    }
  }

  async onModuleDestroy() {
    if (!process.env.VERCEL) {
      await this.$disconnect();
      globalForPrisma.__saladovaPrismaConnected = false;
    }
  }
}
