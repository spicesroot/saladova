import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { UpdateVisibilityDto, RegisterComponentDto } from './visibility.dto';

@Injectable()
export class VisibilityService {
  constructor(private readonly prisma: PrismaService) {}

  async getAllConfigs(platform?: string) {
    const configs = await this.prisma.uiVisibilityConfig.findMany({
      orderBy: { displayOrder: 'asc' },
    });

    const schemaMap: Record<string, { state: string; type: string; parentKey: string | null }> = {};

    for (const c of configs) {
      let effectiveState = c.currentState;

      // Platform override check (e.g. web, android, ios)
      if (platform && c.platformOverrides && typeof c.platformOverrides === 'object') {
        const overrides = c.platformOverrides as Record<string, string>;
        if (overrides[platform.toLowerCase()]) {
          effectiveState = overrides[platform.toLowerCase()] as any;
        }
      }

      schemaMap[c.componentKey] = {
        state: effectiveState,
        type: c.componentType,
        parentKey: c.parentKey,
      };
    }

    return {
      success: true,
      data: schemaMap,
      meta: {
        totalComponents: configs.length,
        timestamp: new Date().toISOString(),
      },
    };
  }

  async updateComponentState(componentKey: string, dto: UpdateVisibilityDto, adminUserId?: string) {
    const existing = await this.prisma.uiVisibilityConfig.findUnique({
      where: { componentKey },
    });

    if (!existing) {
      throw new NotFoundException(`Component key '${componentKey}' not found in registry.`);
    }

    const previousState = existing.currentState;

    const updated = await this.prisma.uiVisibilityConfig.update({
      where: { componentKey },
      data: {
        currentState: dto.currentState as any,
        platformOverrides: (dto.platformOverrides as any) ?? existing.platformOverrides,
        updatedById: adminUserId,
      },
    });

    // Record immutable audit log
    if (adminUserId) {
      await this.prisma.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_VISIBILITY_STATE',
          resourceType: 'UI_VISIBILITY_CONFIG',
          resourceId: componentKey,
          diffJson: {
            componentKey,
            oldState: previousState,
            newState: dto.currentState,
            platformOverrides: dto.platformOverrides,
          },
        },
      });
    }

    return {
      success: true,
      message: `Component '${componentKey}' updated to state '${dto.currentState}'.`,
      component: updated,
    };
  }

  async registerComponent(dto: RegisterComponentDto) {
    return this.prisma.uiVisibilityConfig.upsert({
      where: { componentKey: dto.componentKey },
      update: {
        componentType: dto.componentType as any,
        currentState: (dto.currentState as any) || 'SHOW',
        parentKey: dto.parentKey,
      },
      create: {
        componentKey: dto.componentKey,
        componentType: dto.componentType as any,
        currentState: (dto.currentState as any) || 'SHOW',
        parentKey: dto.parentKey,
      },
    });
  }
}
