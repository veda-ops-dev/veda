-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "public"."EntityType" ADD VALUE 'ga4PropertyTarget';
ALTER TYPE "public"."EntityType" ADD VALUE 'ga4PageObservation';

-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "public"."EventType" ADD VALUE 'GA4_PROPERTY_TARGET_CREATED';
ALTER TYPE "public"."EventType" ADD VALUE 'GA4_PAGE_CAPTURE_RECORDED';

-- CreateTable
CREATE TABLE "public"."Ga4PropertyTarget" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "propertyId" TEXT NOT NULL,
    "canonicalHostName" TEXT NOT NULL,
    "displayName" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Ga4PropertyTarget_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "public"."Ga4PageObservation" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "ga4PropertyTargetId" UUID NOT NULL,
    "captureRef" VARCHAR(255) NOT NULL,
    "hostName" TEXT NOT NULL,
    "pagePath" TEXT NOT NULL,
    "reportingDate" TEXT NOT NULL,
    "capturedAt" TIMESTAMP(3) NOT NULL,
    "sessions" INTEGER NOT NULL,
    "engagedSessions" INTEGER NOT NULL,
    "activeUsers" INTEGER NOT NULL,
    "rawPayload" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Ga4PageObservation_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "public"."Ga4PageBreakdown" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "ga4PageObservationId" UUID NOT NULL,
    "breakdownKind" TEXT NOT NULL,
    "breakdownSignature" TEXT NOT NULL,
    "deviceCategory" TEXT,
    "sessionManualSource" TEXT,
    "sessionManualMedium" TEXT,
    "sessionManualCampaignName" TEXT,
    "sessions" INTEGER NOT NULL,
    "engagedSessions" INTEGER NOT NULL,
    "activeUsers" INTEGER NOT NULL,
    "rawPayload" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Ga4PageBreakdown_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "Ga4PropertyTarget_projectId_idx" ON "public"."Ga4PropertyTarget"("projectId");

-- CreateIndex
CREATE UNIQUE INDEX "Ga4PropertyTarget_projectId_propertyId_canonicalHostName_key" ON "public"."Ga4PropertyTarget"("projectId", "propertyId", "canonicalHostName");

-- CreateIndex
CREATE INDEX "Ga4PageObservation_projectId_reportingDate_idx" ON "public"."Ga4PageObservation"("projectId", "reportingDate");

-- CreateIndex
CREATE INDEX "Ga4PageObservation_projectId_hostName_pagePath_reportingDat_idx" ON "public"."Ga4PageObservation"("projectId", "hostName", "pagePath", "reportingDate");

-- CreateIndex
CREATE INDEX "Ga4PageObservation_ga4PropertyTargetId_capturedAt_idx" ON "public"."Ga4PageObservation"("ga4PropertyTargetId", "capturedAt");

-- CreateIndex
CREATE INDEX "Ga4PageObservation_projectId_ga4PropertyTargetId_reportingD_idx" ON "public"."Ga4PageObservation"("projectId", "ga4PropertyTargetId", "reportingDate");

-- CreateIndex
CREATE UNIQUE INDEX "Ga4PageObservation_projectId_ga4PropertyTargetId_hostName_p_key" ON "public"."Ga4PageObservation"("projectId", "ga4PropertyTargetId", "hostName", "pagePath", "reportingDate", "captureRef");

-- CreateIndex
CREATE INDEX "Ga4PageBreakdown_projectId_idx" ON "public"."Ga4PageBreakdown"("projectId");

-- CreateIndex
CREATE INDEX "Ga4PageBreakdown_ga4PageObservationId_idx" ON "public"."Ga4PageBreakdown"("ga4PageObservationId");

-- CreateIndex
CREATE UNIQUE INDEX "Ga4PageBreakdown_ga4PageObservationId_breakdownKind_breakdo_key" ON "public"."Ga4PageBreakdown"("ga4PageObservationId", "breakdownKind", "breakdownSignature");

-- AddForeignKey
ALTER TABLE "public"."Ga4PropertyTarget" ADD CONSTRAINT "Ga4PropertyTarget_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."Ga4PageObservation" ADD CONSTRAINT "Ga4PageObservation_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."Ga4PageObservation" ADD CONSTRAINT "Ga4PageObservation_ga4PropertyTargetId_fkey" FOREIGN KEY ("ga4PropertyTargetId") REFERENCES "public"."Ga4PropertyTarget"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."Ga4PageBreakdown" ADD CONSTRAINT "Ga4PageBreakdown_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."Ga4PageBreakdown" ADD CONSTRAINT "Ga4PageBreakdown_ga4PageObservationId_fkey" FOREIGN KEY ("ga4PageObservationId") REFERENCES "public"."Ga4PageObservation"("id") ON DELETE CASCADE ON UPDATE CASCADE;
