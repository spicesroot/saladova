import { Injectable, NotFoundException, BadRequestException, Optional } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { InventoryService } from '../inventory/inventory.service';
import {
  assertUnitsCompatible,
  convertQuantity,
  normalizeUnit,
} from '../inventory/unit-conversion.util';
import { NotificationsService } from '../notifications/notifications.service';
import {
  CreateSupplierDto,
  CreatePurchaseOrderDto,
  UpdatePurchaseOrderDto,
  ReceivePurchaseOrderDto,
} from './operations.dto';

@Injectable()
export class OperationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly inventoryService: InventoryService,
    @Optional() private readonly notificationsService?: NotificationsService,
  ) {}

  // -------------------------------------------------------------
  // 3. SUPPLIER AND PURCHASE ORDER MANAGEMENT
  // -------------------------------------------------------------

  async getSuppliers(query?: {
    search?: string;
    division?: string;
    isActive?: string;
  }) {
    const where: any = {};
    if (query?.isActive === 'true') where.isActive = true;
    else if (query?.isActive === 'false') where.isActive = false;

    if (query?.division && query.division !== 'ALL') {
      where.divisions = { has: query.division };
    }

    if (query?.search && query.search.trim()) {
      const s = query.search.trim();
      where.OR = [
        { name: { contains: s, mode: 'insensitive' } },
        { code: { contains: s, mode: 'insensitive' } },
        { contactPerson: { contains: s, mode: 'insensitive' } },
        { phone: { contains: s, mode: 'insensitive' } },
        { email: { contains: s, mode: 'insensitive' } },
      ];
    }

    return this.prisma.supplier.findMany({
      where,
      include: {
        _count: { select: { inventoryItems: true, purchaseOrders: true } },
      },
      orderBy: [{ isActive: 'desc' }, { name: 'asc' }],
    });
  }

  async getSupplierById(id: string) {
    const supplier = await this.prisma.supplier.findUnique({
      where: { id },
      include: {
        _count: { select: { inventoryItems: true, purchaseOrders: true } },
        purchaseOrders: {
          take: 50,
          orderBy: { createdAt: 'desc' },
          include: {
            items: { include: { inventoryItem: true } },
          },
        },
      },
    });
    if (!supplier) throw new NotFoundException('Supplier not found.');
    return supplier;
  }

  async createSupplier(dto: CreateSupplierDto, adminUserId: string) {
    const existing = await this.prisma.supplier.findUnique({ where: { code: dto.code } });
    if (existing) throw new BadRequestException(`Supplier with code ${dto.code} already exists.`);

    const sup = await this.prisma.supplier.create({
      data: {
        code: dto.code.trim(),
        name: dto.name.trim(),
        contactPerson: dto.contactPerson?.trim(),
        phone: dto.phone?.trim(),
        email: dto.email?.trim(),
        address: dto.address?.trim(),
        postalCode: dto.postalCode?.trim(),
        paymentTerms: dto.paymentTerms?.trim(),
        notes: dto.notes?.trim(),
        divisions: (dto.divisions as any) ?? [],
        isActive: dto.isActive ?? true,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_SUPPLIER',
        resourceType: 'SUPPLIER',
        resourceId: sup.id,
        diffJson: { ...dto } as any,
      },
    });

    return sup;
  }

  async updateSupplier(id: string, dto: Partial<CreateSupplierDto>, adminUserId: string) {
    const sup = await this.prisma.supplier.findUnique({ where: { id } });
    if (!sup) throw new NotFoundException('Supplier not found.');

    if (dto.code && dto.code.trim() !== sup.code) {
      const dup = await this.prisma.supplier.findUnique({ where: { code: dto.code.trim() } });
      if (dup) throw new BadRequestException(`Supplier with code ${dto.code} already exists.`);
    }

    const updated = await this.prisma.supplier.update({
      where: { id },
      data: {
        ...(dto.code !== undefined ? { code: dto.code.trim() } : {}),
        ...(dto.name !== undefined ? { name: dto.name.trim() } : {}),
        ...(dto.contactPerson !== undefined ? { contactPerson: dto.contactPerson?.trim() } : {}),
        ...(dto.phone !== undefined ? { phone: dto.phone?.trim() } : {}),
        ...(dto.email !== undefined ? { email: dto.email?.trim() } : {}),
        ...(dto.address !== undefined ? { address: dto.address?.trim() } : {}),
        ...(dto.postalCode !== undefined ? { postalCode: dto.postalCode?.trim() } : {}),
        ...(dto.paymentTerms !== undefined ? { paymentTerms: dto.paymentTerms?.trim() } : {}),
        ...(dto.notes !== undefined ? { notes: dto.notes?.trim() } : {}),
        ...(dto.divisions !== undefined ? { divisions: dto.divisions as any } : {}),
        ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_SUPPLIER',
        resourceType: 'SUPPLIER',
        resourceId: id,
        diffJson: { previous: sup, updated: dto } as any,
      },
    });

    return updated;
  }

  async getPurchaseOrders(query?: {
    status?: string;
    supplierId?: string;
    division?: string;
    search?: string;
    fromDate?: string;
    toDate?: string;
  }) {
    const where: any = {};
    if (query?.status && query.status !== 'ALL') where.status = query.status;
    if (query?.supplierId && query.supplierId !== 'ALL') where.supplierId = query.supplierId;
    if (query?.division && query.division !== 'ALL') {
      where.division = query.division === 'UNCLASSIFIED' ? null : query.division;
    }
    if (query?.search && query.search.trim()) {
      const s = query.search.trim();
      where.OR = [
        { poNumber: { contains: s, mode: 'insensitive' } },
        { supplier: { name: { contains: s, mode: 'insensitive' } } },
      ];
    }
    if (query?.fromDate || query?.toDate) {
      where.createdAt = {};
      if (query.fromDate) where.createdAt.gte = new Date(`${query.fromDate}T00:00:00.000Z`);
      if (query.toDate) where.createdAt.lte = new Date(`${query.toDate}T23:59:59.999Z`);
    }

    return this.prisma.purchaseOrder.findMany({
      where,
      include: {
        supplier: true,
        approvedBy: { select: { fullName: true, email: true } },
        items: { include: { inventoryItem: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getPurchaseOrderById(id: string) {
    const po = await this.prisma.purchaseOrder.findUnique({
      where: { id },
      include: {
        supplier: true,
        approvedBy: { select: { fullName: true, email: true } },
        items: { include: { inventoryItem: true } },
      },
    });
    if (!po) throw new NotFoundException('Purchase order not found.');
    return po;
  }

  private async preparePurchaseOrderLines(
    supplier: any,
    requestedDivision: string | undefined,
    items: Array<{
      inventoryItemId: string;
      orderedQuantity: number;
      unitOfMeasure: string;
      unitCost: number;
    }>,
  ) {
    if (!supplier.isActive) {
      throw new BadRequestException(`Supplier "${supplier.name}" is inactive.`);
    }
    if (!items || items.length === 0) {
      throw new BadRequestException('Purchase order must contain at least one item.');
    }

    const invIds = Array.from(new Set(items.map((i) => i.inventoryItemId)));
    const invItems = await this.prisma.inventoryItem.findMany({
      where: { id: { in: invIds } },
    });
    const invMap = new Map(invItems.map((it) => [it.id, it]));

    let resolvedDivision = requestedDivision;
    if (!resolvedDivision) {
      const divs = new Set(
        invItems.map((i) => i.division).filter((d): d is any => d != null),
      );
      if (divs.size === 1) {
        resolvedDivision = Array.from(divs)[0];
      }
    }
    if (!resolvedDivision) {
      throw new BadRequestException(
        'Purchase order business division (SALADOVA_FRESH or SPICES_ROOTS_PANTRY) is required.',
      );
    }

    if (
      Array.isArray(supplier.divisions) &&
      supplier.divisions.length > 0 &&
      !supplier.divisions.includes(resolvedDivision)
    ) {
      throw new BadRequestException(
        `Supplier "${supplier.name}" does not serve business division ${resolvedDivision}.`,
      );
    }

    let subtotal = 0;
    const itemsData = items.map((it) => {
      const invItem = invMap.get(it.inventoryItemId);
      if (!invItem) {
        throw new NotFoundException(
          `Inventory item with ID ${it.inventoryItemId} not found.`,
        );
      }
      if (!invItem.isActive) {
        throw new BadRequestException(`Inventory item "${invItem.name}" is inactive.`);
      }
      if (invItem.division && invItem.division !== resolvedDivision) {
        throw new BadRequestException(
          `Inventory item "${invItem.name}" (${invItem.division}) cannot be added to a ${resolvedDivision} Purchase Order.`,
        );
      }
      assertUnitsCompatible(
        it.unitOfMeasure,
        invItem.unitOfMeasure,
        `Purchase Order item "${invItem.name}"`,
      );
      const canonicalUnit = normalizeUnit(it.unitOfMeasure);
      const lineCost = Math.round(Number(it.orderedQuantity) * Number(it.unitCost) * 100) / 100;
      subtotal += lineCost;
      return {
        inventoryItemId: it.inventoryItemId,
        orderedQuantity: Number(it.orderedQuantity),
        receivedQuantity: 0,
        unitOfMeasure: canonicalUnit,
        unitCost: Number(it.unitCost),
        totalCost: lineCost,
      };
    });

    subtotal = Math.round(subtotal * 100) / 100;
    return { resolvedDivision, itemsData, subtotal };
  }

  async createPurchaseOrder(dto: CreatePurchaseOrderDto, adminUserId: string) {
    const supplier = await this.prisma.supplier.findUnique({ where: { id: dto.supplierId } });
    if (!supplier) throw new NotFoundException('Supplier not found.');

    const { resolvedDivision, itemsData, subtotal } =
      await this.preparePurchaseOrderLines(supplier, dto.division, dto.items);

    const taxAmount = Math.round(Number(dto.taxAmount ?? 0) * 100) / 100;
    const totalAmount = Math.round((subtotal + taxAmount) * 100) / 100;
    const poNumber = `PO-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    const po = await this.prisma.purchaseOrder.create({
      data: {
        poNumber,
        supplierId: supplier.id,
        division: resolvedDivision as any,
        status: 'PENDING_APPROVAL',
        subtotal,
        taxAmount,
        totalAmount,
        expectedDeliveryDate: dto.expectedDeliveryDate ? new Date(dto.expectedDeliveryDate) : null,
        notes: dto.notes,
        items: { create: itemsData },
      },
      include: {
        supplier: true,
        items: { include: { inventoryItem: true } },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: po.id,
        diffJson: {
          poNumber,
          supplier: supplier.name,
          division: resolvedDivision,
          totalAmount,
          itemsCount: itemsData.length,
        },
      },
    });

    return po;
  }

  async updatePurchaseOrder(
    id: string,
    dto: UpdatePurchaseOrderDto,
    adminUserId: string,
  ) {
    const existing = await this.getPurchaseOrderById(id);
    if (existing.status !== 'DRAFT' && existing.status !== 'PENDING_APPROVAL') {
      throw new BadRequestException(
        `Cannot edit PO in status ${existing.status}. Only DRAFT or PENDING_APPROVAL POs can be edited.`,
      );
    }

    const nextSupplierId = dto.supplierId ?? existing.supplierId;
    const supplier = await this.prisma.supplier.findUnique({
      where: { id: nextSupplierId },
    });
    if (!supplier) throw new NotFoundException('Supplier not found.');

    const nextDivision = (dto.division ?? existing.division ?? undefined) as
      | string
      | undefined;
    const sourceItems =
      dto.items ??
      existing.items.map((it) => ({
        inventoryItemId: it.inventoryItemId,
        orderedQuantity: Number(it.orderedQuantity),
        unitOfMeasure: it.unitOfMeasure,
        unitCost: Number(it.unitCost),
      }));

    const { resolvedDivision, itemsData, subtotal } =
      await this.preparePurchaseOrderLines(supplier, nextDivision, sourceItems);

    const taxAmount = Math.round(Number(dto.taxAmount ?? existing.taxAmount) * 100) / 100;
    const totalAmount = Math.round((subtotal + taxAmount) * 100) / 100;

    const updated = await this.prisma.$transaction(async (tx) => {
      await tx.purchaseOrderItem.deleteMany({ where: { purchaseOrderId: id } });
      return tx.purchaseOrder.update({
        where: { id },
        data: {
          supplierId: supplier.id,
          division: resolvedDivision as any,
          subtotal,
          taxAmount,
          totalAmount,
          ...(dto.expectedDeliveryDate !== undefined
            ? {
                expectedDeliveryDate: dto.expectedDeliveryDate
                  ? new Date(dto.expectedDeliveryDate)
                  : null,
              }
            : {}),
          ...(dto.notes !== undefined ? { notes: dto.notes } : {}),
          items: { create: itemsData },
        },
        include: {
          supplier: true,
          approvedBy: { select: { fullName: true, email: true } },
          items: { include: { inventoryItem: true } },
        },
      });
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: existing.poNumber, totalAmount, itemsCount: itemsData.length },
      },
    });

    return updated;
  }

  async cancelPurchaseOrder(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (!['DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'ORDERED'].includes(po.status)) {
      throw new BadRequestException(`Cannot cancel PO in status ${po.status}.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: { status: 'CANCELLED' },
      include: { supplier: true, items: { include: { inventoryItem: true } } },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CANCEL_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, previousStatus: po.status, status: 'CANCELLED' },
      },
    });

    return updated;
  }

  async approvePurchaseOrder(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (po.status !== 'PENDING_APPROVAL' && po.status !== 'DRAFT') {
      throw new BadRequestException(`Cannot approve PO in status ${po.status}.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: {
        status: 'APPROVED',
        approvedById: adminUserId,
        approvedAt: new Date(),
      },
      include: { supplier: true, items: true },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'APPROVE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, status: 'APPROVED' },
      },
    });

    return updated;
  }

  async markPoOrdered(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (po.status !== 'APPROVED') {
      throw new BadRequestException(`PO must be in APPROVED state to mark as ORDERED.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: { status: 'ORDERED' },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'ORDER_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, status: 'ORDERED' },
      },
    });

    return updated;
  }

  async receivePurchaseOrderStock(id: string, dto: ReceivePurchaseOrderDto, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (!['ORDERED', 'APPROVED', 'PARTIALLY_RECEIVED'].includes(po.status)) {
      throw new BadRequestException(`Cannot receive stock for PO in status ${po.status}.`);
    }
    if (!dto.receivedItems || dto.receivedItems.length === 0) {
      throw new BadRequestException('At least one received item is required.');
    }
    const seenIds = new Set<string>();
    for (const rec of dto.receivedItems) {
      if (seenIds.has(rec.purchaseOrderItemId)) {
        throw new BadRequestException('Duplicate purchaseOrderItemId in receiving payload.');
      }
      seenIds.add(rec.purchaseOrderItemId);
    }

    const receivedDateNote = dto.receivedDate ? ` on ${dto.receivedDate}` : '';

    // Process receiving for each received item in transaction
    await this.prisma.$transaction(async (tx) => {
      for (const rec of dto.receivedItems) {
        const poItem = await tx.purchaseOrderItem.findUnique({
          where: { id: rec.purchaseOrderItemId },
          include: { inventoryItem: true },
        });
        if (!poItem || poItem.purchaseOrderId !== po.id) {
          throw new NotFoundException(
            `Purchase order item ${rec.purchaseOrderItemId} not found on PO ${po.poNumber}.`,
          );
        }

        const ordered = Number(poItem.orderedQuantity);
        const alreadyReceived = Number(poItem.receivedQuantity);
        const remaining = Math.round((ordered - alreadyReceived) * 10000) / 10000;
        const incomingQty = Number(rec.receivedQuantity);

        if (remaining <= 0) {
          throw new BadRequestException(
            `Item "${poItem.inventoryItem.name}" is already fully received (${alreadyReceived}/${ordered} ${poItem.unitOfMeasure}).`,
          );
        }
        if (incomingQty > remaining + 0.0001) {
          throw new BadRequestException(
            `Cannot receive ${incomingQty} ${poItem.unitOfMeasure} for "${poItem.inventoryItem.name}". Only ${remaining} ${poItem.unitOfMeasure} remaining.`,
          );
        }

        const newReceivedQty = Math.round((alreadyReceived + incomingQty) * 10000) / 10000;
        await tx.purchaseOrderItem.update({
          where: { id: poItem.id },
          data: { receivedQuantity: newReceivedQty },
        });

        // Update Inventory Item Stock with unit conversion
        const receivedInItemUnit = convertQuantity(
          incomingQty,
          poItem.unitOfMeasure,
          poItem.inventoryItem.unitOfMeasure,
        );
        const currentStock = Number(poItem.inventoryItem.currentStock);
        const currentAvailable = Number(poItem.inventoryItem.availableStock);
        const currentCost = Number(poItem.inventoryItem.unitCost);
        const newStock = Math.round((currentStock + receivedInItemUnit) * 10000) / 10000;
        const newAvailable = Math.round((currentAvailable + receivedInItemUnit) * 10000) / 10000;

        // Weighted average unit cost in the inventory item's canonical unit
        const unitFactor = convertQuantity(
          1,
          poItem.unitOfMeasure,
          poItem.inventoryItem.unitOfMeasure,
        );
        const incomingUnitCostInItemUnit =
          unitFactor > 0 ? Number(poItem.unitCost) / unitFactor : Number(poItem.unitCost);
        const nextUnitCost =
          newStock > 0 && incomingUnitCostInItemUnit > 0
            ? Math.round(
                ((currentStock * currentCost + receivedInItemUnit * incomingUnitCostInItemUnit) /
                  newStock) *
                  100,
              ) / 100
            : currentCost;

        await tx.inventoryItem.update({
          where: { id: poItem.inventoryItemId },
          data: {
            currentStock: newStock,
            availableStock: newAvailable,
            unitCost: nextUnitCost,
          },
        });

        // Record STOCK_RECEIVED Movement
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: poItem.inventoryItemId,
            movementType: 'STOCK_RECEIVED',
            quantity: receivedInItemUnit,
            unitOfMeasure: poItem.inventoryItem.unitOfMeasure,
            previousStock: currentStock,
            newStock,
            referenceType: 'PURCHASE_ORDER',
            referenceId: po.poNumber,
            reason: `Stock receipt against PO #${po.poNumber} (Supplier: ${po.supplier.name})${receivedDateNote}`,
            adminUserId,
            batchNumber: rec.batchNumber,
            expiryDate: rec.expiryDate ? new Date(rec.expiryDate) : null,
          },
        });
      }

      // Check if all items fully received
      const updatedPoItems = await tx.purchaseOrderItem.findMany({
        where: { purchaseOrderId: po.id },
      });
      const allFullyReceived = updatedPoItems.every(
        (it) => Number(it.receivedQuantity) >= Number(it.orderedQuantity),
      );
      const newPoStatus = allFullyReceived ? 'RECEIVED' : 'PARTIALLY_RECEIVED';

      await tx.purchaseOrder.update({
        where: { id: po.id },
        data: { status: newPoStatus },
      });

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'RECEIVE_PURCHASE_ORDER_STOCK',
          resourceType: 'PURCHASE_ORDER',
          resourceId: po.id,
          diffJson: {
            poNumber: po.poNumber,
            receivedItemsCount: dto.receivedItems.length,
            newStatus: newPoStatus,
          },
        },
      });
    });

    return this.getPurchaseOrderById(id);
  }

}
