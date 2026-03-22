-- CreateEnum
CREATE TYPE "public"."ScPropertyType" AS ENUM ('domain', 'url_prefix');

-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "public"."EntityType" ADD VALUE 'scPropertyTarget';
ALTER TYPE "public"."EntityType" ADD VALUE 'scPageObservation';
ALTER TYPE "public"."EntityType" ADD VALUE 'scUrlInspection';

-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "public"."EventType" ADD VALUE 'SC_PROPERTY_TARGET_CREATED';
ALTER TYPE "public"."EventType" ADD VALUE 'SC_PAGE_CAPTURE_RECORDED';
ALTER TYPE "public"."EventType" ADD VALUE 'SC_URL_INSPECTION_RECORDED';

-- CreateTable
CREATE TABLE "public"."ScPropertyTarget" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "siteUrl" TEXT NOT NULL,
    "propertyType" "public"."ScPropertyType" NOT NULL,
    "displayName" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ScPropertyTarget_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "public"."ScPageObservation" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "scPropertyTargetId" UUID NOT NULL,
    "captureRef" VARCHAR(255) NOT NULL,
    "page" TEXT NOT NULL,
    "reportingDate" TEXT NOT NULL,
    "capturedAt" TIMESTAMP(3) NOT NULL,
    "dataState" TEXT NOT NULL DEFAULT 'final',
    "clicks" INTEGER NOT NULL,
    "impressions" INTEGER NOT NULL,
    "ctr" DOUBLE PRECISION NOT NULL,
    "position" DOUBLE PRECISION NOT NULL,
    "rawPayload" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ScPageObservation_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "public"."ScUrlInspection" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "projectId" UUID NOT NULL,
    "scPropertyTargetId" UUID NOT NULL,
    "captureRef" VARCHAR(255) NOT NULL,
    "inspectedUrl" TEXT NOT NULL,
    "capturedAt" TIMESTAMP(3) NOT NULL,
    "verdict" TEXT NOT NULL,
    "coverageState" TEXT,
    "robotsTxtState" TEXT,
    "indexingState" TEXT,
    "pageFetchState" TEXT,
    "googleCanonical" TEXT,
    "userCanonical" TEXT,
    "lastCrawlTime" TEXT,
    "crawledAs" TEXT,
    "rawPayload" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ScUrlInspection_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "ScPropertyTarget_projectId_idx" ON "public"."ScPropertyTarget"("projectId");

-- CreateIndex
CREATE UNIQUE INDEX "ScPropertyTarget_projectId_siteUrl_key" ON "public"."ScPropertyTarget"("projectId", "siteUrl");

-- CreateIndex
CREATE INDEX "ScPageObservation_projectId_reportingDate_idx" ON "public"."ScPageObservation"("projectId", "reportingDate");

-- CreateIndex
CREATE INDEX "ScPageObservation_projectId_page_reportingDate_idx" ON "public"."ScPageObservation"("projectId", "page", "reportingDate");

-- CreateIndex
CREATE INDEX "ScPageObservation_scPropertyTargetId_capturedAt_idx" ON "public"."ScPageObservation"("scPropertyTargetId", "capturedAt");

-- CreateIndex
CREATE INDEX "ScPageObservation_projectId_scPropertyTargetId_reportingDat_idx" ON "public"."ScPageObservation"("projectId", "scPropertyTargetId", "reportingDate");

-- CreateIndex
CREATE UNIQUE INDEX "ScPageObservation_projectId_scPropertyTargetId_page_reporti_key" ON "public"."ScPageObservation"("projectId", "scPropertyTargetId", "page", "reportingDate", "captureRef");

-- CreateIndex
CREATE INDEX "ScUrlInspection_projectId_inspectedUrl_idx" ON "public"."ScUrlInspection"("projectId", "inspectedUrl");

-- CreateIndex
CREATE INDEX "ScUrlInspection_scPropertyTargetId_capturedAt_idx" ON "public"."ScUrlInspection"("scPropertyTargetId", "capturedAt");

-- CreateIndex
CREATE INDEX "ScUrlInspection_projectId_idx" ON "public"."ScUrlInspection"("projectId");

-- CreateIndex
CREATE UNIQUE INDEX "ScUrlInspection_projectId_scPropertyTargetId_inspectedUrl_c_key" ON "public"."ScUrlInspection"("projectId", "scPropertyTargetId", "inspectedUrl", "captureRef");

-- AddForeignKey
ALTER TABLE "public"."ScPropertyTarget" ADD CONSTRAINT "ScPropertyTarget_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."ScPageObservation" ADD CONSTRAINT "ScPageObservation_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."ScPageObservation" ADD CONSTRAINT "ScPageObservation_scPropertyTargetId_fkey" FOREIGN KEY ("scPropertyTargetId") REFERENCES "public"."ScPropertyTarget"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."ScUrlInspection" ADD CONSTRAINT "ScUrlInspection_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "public"."Project"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "public"."ScUrlInspection" ADD CONSTRAINT "ScUrlInspection_scPropertyTargetId_fkey" FOREIGN KEY ("scPropertyTargetId") REFERENCES "public"."ScPropertyTarget"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
