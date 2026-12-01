-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "OrganizationTier" AS ENUM ('FREE', 'PRO', 'BUSINESS', 'ENTERPRISE', 'ADMIN');

-- CreateEnum
CREATE TYPE "Role" AS ENUM ('OWNER', 'ADMIN', 'MEMBER', 'VIEWER', 'CUSTOM');

-- CreateEnum
CREATE TYPE "Platform" AS ENUM ('INSTAGRAM', 'FACEBOOK', 'META', 'TIKTOK', 'YOUTUBE', 'PINTEREST', 'GOOGLE_BUSINESS', 'LINKEDIN', 'BLUESKY', 'THREADS', 'MANUAL');

-- CreateEnum
CREATE TYPE "PostType" AS ENUM ('FEED', 'REEL', 'STORY', 'CAROUSEL', 'PIN', 'VIDEO', 'ARTICLE', 'THREAD');

-- CreateEnum
CREATE TYPE "PostStatus" AS ENUM ('DRAFT', 'SCHEDULED', 'PUBLISHING', 'PUBLISHED', 'FAILED');

-- CreateEnum
CREATE TYPE "SebReportTrigger" AS ENUM ('PROACTIVE', 'MANUAL', 'CHAT');

-- CreateEnum
CREATE TYPE "SebReportStatus" AS ENUM ('GENERATING', 'COMPLETED', 'FAILED');

-- CreateEnum
CREATE TYPE "SebRecommendationCategory" AS ENUM ('CONTENT_STRATEGY', 'CAPTION', 'CREATIVE', 'VIDEO', 'TIMING', 'HASHTAG', 'PLATFORM', 'COMPETITOR', 'BRAND');

-- CreateEnum
CREATE TYPE "SebRecommendationPriority" AS ENUM ('LOW', 'MEDIUM', 'HIGH');

-- CreateEnum
CREATE TYPE "SebRecommendationStatus" AS ENUM ('NEW', 'IN_PROGRESS', 'DONE', 'DISMISSED');

-- CreateEnum
CREATE TYPE "SebChatRole" AS ENUM ('USER', 'ASSISTANT', 'SYSTEM');

-- CreateEnum
CREATE TYPE "SebExperimentStatus" AS ENUM ('PLANNED', 'RUNNING', 'COMPLETED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "ShopSyncStatus" AS ENUM ('PENDING', 'SYNCING', 'SYNCED', 'FAILED');

-- CreateEnum
CREATE TYPE "CatalogSource" AS ENUM ('META', 'SHOPIFY', 'WOOCOMMERCE', 'MANUAL');

-- CreateEnum
CREATE TYPE "InboxWorkflowStatus" AS ENUM ('OPEN', 'RESOLVED', 'SNOOZED');

-- CreateEnum
CREATE TYPE "InboxEntityType" AS ENUM ('COMMENT', 'MENTION', 'DM', 'REVIEW');

-- CreateEnum
CREATE TYPE "DraftAction" AS ENUM ('ACCEPTED', 'MODIFIED', 'DISMISSED', 'EXPIRED');

-- CreateEnum
CREATE TYPE "QueueFillMode" AS ENUM ('NEXT', 'LAST', 'AVAILABLE');

-- CreateEnum
CREATE TYPE "QueueItemStatus" AS ENUM ('PENDING', 'SCHEDULED', 'CANCELLED', 'FAILED');

-- CreateEnum
CREATE TYPE "BulkUploadKind" AS ENUM ('FILES', 'CSV', 'LIBRARY', 'API');

-- CreateEnum
CREATE TYPE "BulkUploadStatus" AS ENUM ('PENDING', 'PROCESSING', 'COMPLETED', 'PARTIAL', 'FAILED', 'CANCELLING', 'CANCELLED');

-- CreateEnum
CREATE TYPE "BulkUploadItemStatus" AS ENUM ('PENDING', 'COMPLETED', 'FAILED', 'SKIPPED');

-- CreateTable
CREATE TABLE "User" (
    "id" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "name" TEXT,
    "image" TEXT,
    "password" TEXT,
    "emailVerified" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "isSuperAdmin" BOOLEAN NOT NULL DEFAULT false,
    "bannedAt" TIMESTAMP(3),
    "banReason" TEXT,
    "twoFactorEnabled" BOOLEAN NOT NULL DEFAULT false,
    "twoFactorSecret" TEXT,
    "backupCodes" TEXT[],

    CONSTRAINT "User_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ProcessedWebhookEvent" (
    "eventId" TEXT NOT NULL,
    "processedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ProcessedWebhookEvent_pkey" PRIMARY KEY ("eventId")
);

-- CreateTable
CREATE TABLE "IncomingWebhook" (
    "id" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "payload" JSONB,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "runAt" TIMESTAMP(3) DEFAULT CURRENT_TIMESTAMP,
    "expiresAt" TIMESTAMP(3),

    CONSTRAINT "IncomingWebhook_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Account" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "provider" TEXT NOT NULL,
    "providerAccountId" TEXT NOT NULL,
    "refresh_token" TEXT,
    "access_token" TEXT,
    "expires_at" INTEGER,
    "token_type" TEXT,
    "scope" TEXT,
    "id_token" TEXT,
    "session_state" TEXT,

    CONSTRAINT "Account_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Session" (
    "id" TEXT NOT NULL,
    "sessionToken" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "expires" TIMESTAMP(3) NOT NULL,
    "userAgent" TEXT,
    "ipAddress" TEXT,
    "deviceName" TEXT,
    "lastUsedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Session_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "VerificationToken" (
    "identifier" TEXT NOT NULL,
    "token" TEXT NOT NULL,
    "expires" TIMESTAMP(3) NOT NULL
);

-- CreateTable
CREATE TABLE "Organization" (
    "id" TEXT NOT NULL,
    "pillarsInitializedAt" TIMESTAMP(3),
    "name" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "logo" TEXT,
    "tier" "OrganizationTier" NOT NULL DEFAULT 'FREE',
    "maxMembers" INTEGER NOT NULL DEFAULT 5,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "stripeCustomerId" TEXT,
    "stripeSubscriptionId" TEXT,
    "stripePriceId" TEXT,
    "subscriptionStatus" TEXT,
    "currentPeriodEnd" TIMESTAMP(3),
    "cancelAtPeriodEnd" BOOLEAN NOT NULL DEFAULT false,
    "timezone" TEXT NOT NULL DEFAULT 'UTC',
    "accentColor" TEXT NOT NULL DEFAULT '#D4A574',
    "accentColorAlt" TEXT NOT NULL DEFAULT '#E8B4B8',
    "darkMode" BOOLEAN NOT NULL DEFAULT false,
    "aiDraftsEnabled" BOOLEAN NOT NULL DEFAULT true,
    "mediaAutoTagEnabled" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "Organization_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishingApiKey" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "keyHash" TEXT NOT NULL,
    "keyPrefix" TEXT NOT NULL,
    "scopes" TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "revokedAt" TIMESTAMP(3),

    CONSTRAINT "PublishingApiKey_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishingRequest" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "requestId" TEXT NOT NULL,
    "payloadHash" TEXT NOT NULL,
    "result" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PublishingRequest_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "OrganizationMember" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "role" "Role" NOT NULL DEFAULT 'MEMBER',
    "customRoleId" TEXT,
    "joinedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "OrganizationMember_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Notification" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT,
    "title" TEXT NOT NULL,
    "message" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "link" TEXT,
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Notification_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SyncedDraft" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT,
    "caption" TEXT NOT NULL,
    "mediaIds" TEXT[],
    "platformAccountIds" TEXT[],
    "scheduledAt" TEXT,
    "contentHash" TEXT NOT NULL,
    "lastClientSavedAt" TIMESTAMP(3),
    "lastSavedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SyncedDraft_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AuditLog" (
    "id" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "actorId" TEXT NOT NULL,
    "targetId" TEXT,
    "targetType" TEXT,
    "metadata" JSONB,
    "ipAddress" TEXT,
    "userAgent" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AuditLog_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PlatformSettings" (
    "id" TEXT NOT NULL DEFAULT 'platform_settings',
    "registrationEnabled" BOOLEAN NOT NULL DEFAULT true,
    "maintenanceMode" BOOLEAN NOT NULL DEFAULT false,
    "maintenanceMessage" TEXT,
    "maxOrganizationsPerUser" INTEGER NOT NULL DEFAULT 5,
    "maxMembersPerOrganization" INTEGER NOT NULL DEFAULT 20,
    "rateLimitRequestsPerMinute" INTEGER NOT NULL DEFAULT 100,
    "tiktokDiscoveryToken" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PlatformSettings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PlanConfig" (
    "tier" TEXT NOT NULL,
    "displayName" TEXT NOT NULL DEFAULT '',
    "description" TEXT NOT NULL DEFAULT '',
    "color" TEXT NOT NULL DEFAULT '#6B7280',
    "priceMonthly" INTEGER NOT NULL DEFAULT 0,
    "pricingLabel" TEXT NOT NULL DEFAULT '$0',
    "pricingPeriod" TEXT NOT NULL DEFAULT '/mo',
    "popular" BOOLEAN NOT NULL DEFAULT false,
    "ctaText" TEXT NOT NULL DEFAULT 'Get Started',
    "socialAccounts" INTEGER NOT NULL DEFAULT 3,
    "teamMembers" INTEGER NOT NULL DEFAULT 2,
    "scheduledPostsPerMonth" INTEGER NOT NULL DEFAULT 30,
    "aiGenerationsPerMonth" INTEGER NOT NULL DEFAULT 10,
    "competitorTracking" INTEGER NOT NULL DEFAULT 0,
    "analyticsExport" BOOLEAN NOT NULL DEFAULT false,
    "customBranding" BOOLEAN NOT NULL DEFAULT false,
    "prioritySupport" BOOLEAN NOT NULL DEFAULT false,
    "featureBullets" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PlanConfig_pkey" PRIMARY KEY ("tier")
);

-- CreateTable
CREATE TABLE "GlobalPlatformCredential" (
    "id" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "clientId" TEXT NOT NULL,
    "clientSecret" TEXT NOT NULL,
    "webhookVerifyToken" TEXT,
    "isConfigured" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "GlobalPlatformCredential_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "GlobalAISettings" (
    "id" TEXT NOT NULL DEFAULT 'global_ai_settings',
    "apiKey" TEXT NOT NULL,
    "selectedModel" TEXT,
    "modelName" TEXT,
    "isConfigured" BOOLEAN NOT NULL DEFAULT false,
    "sebEnabled" BOOLEAN NOT NULL DEFAULT true,
    "sebProactiveEnabled" BOOLEAN NOT NULL DEFAULT true,
    "sebModel" TEXT,
    "sebModelName" TEXT,
    "sebSystemPrompt" TEXT,
    "sebTemperature" DOUBLE PRECISION NOT NULL DEFAULT 0.55,
    "sebRefreshCadence" TEXT NOT NULL DEFAULT 'daily',
    "sebMaxVideoFrames" INTEGER NOT NULL DEFAULT 20,
    "sebMaxReportsPerDay" INTEGER NOT NULL DEFAULT 3,
    "sebMaxChatsPerDay" INTEGER NOT NULL DEFAULT 30,
    "sebMaxVideosPerReport" INTEGER NOT NULL DEFAULT 10,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "GlobalAISettings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "GlobalIntegrationSettings" (
    "id" TEXT NOT NULL DEFAULT 'global_integration_settings',
    "stripeSecretKey" TEXT,
    "stripePublishableKey" TEXT,
    "stripeWebhookSecret" TEXT,
    "stripeProPriceId" TEXT,
    "stripeBusinessPriceId" TEXT,
    "stripeEnterprisePriceId" TEXT,
    "stripeTrialDays" INTEGER NOT NULL DEFAULT 0,
    "stripeConfigured" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "GlobalIntegrationSettings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Permission" (
    "id" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "category" TEXT NOT NULL,
    "description" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Permission_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CustomRole" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "color" TEXT NOT NULL DEFAULT '#6B7280',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "CustomRole_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "RolePermission" (
    "id" TEXT NOT NULL,
    "customRoleId" TEXT NOT NULL,
    "permissionId" TEXT NOT NULL,

    CONSTRAINT "RolePermission_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SocialAccount" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "platformId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "username" TEXT,
    "customPlatformName" TEXT,
    "avatar" TEXT,
    "accessToken" TEXT NOT NULL,
    "refreshToken" TEXT,
    "tokenExpiry" TIMESTAMP(3),
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "lastRefreshAt" TIMESTAMP(3),
    "lastRefreshError" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SocialAccount_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PinterestBoardCache" (
    "id" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "boards" JSONB NOT NULL,
    "cachedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expiresAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PinterestBoardCache_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Post" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "caption" TEXT NOT NULL,
    "status" "PostStatus" NOT NULL DEFAULT 'DRAFT',
    "scheduledAt" TIMESTAMP(3),
    "publishedAt" TIMESTAMP(3),
    "autoPublish" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "firstComment" TEXT,
    "isAiGenerated" BOOLEAN NOT NULL DEFAULT false,
    "viralityScore" DOUBLE PRECISION,
    "brandVoiceScore" DOUBLE PRECISION,
    "isExternal" BOOLEAN NOT NULL DEFAULT false,
    "externalId" TEXT,
    "externalUrl" TEXT,
    "externalThumbnailUrl" TEXT,
    "syncedAt" TIMESTAMP(3),
    "platform" "Platform",
    "socialAccountId" TEXT,
    "postType" "PostType" NOT NULL DEFAULT 'FEED',
    "platformPostId" TEXT,
    "callToAction" TEXT,
    "pinTitle" VARCHAR(100),
    "pinLink" TEXT,
    "boardId" TEXT,
    "videoTitle" VARCHAR(100),
    "youtubeCategory" TEXT,
    "youtubePlaylist" TEXT,
    "videoTags" TEXT[],
    "createFirstLike" BOOLEAN NOT NULL DEFAULT false,
    "embeddable" BOOLEAN NOT NULL DEFAULT true,
    "notifySubscribers" BOOLEAN NOT NULL DEFAULT true,
    "madeForKids" BOOLEAN NOT NULL DEFAULT false,
    "youtubePrivacy" TEXT,
    "youtubeCommentsEnabled" BOOLEAN NOT NULL DEFAULT true,
    "linkedinVisibility" TEXT,
    "threadsTopicTag" TEXT,
    "threadsQuotePostId" TEXT,
    "tiktokPrivacyLevel" TEXT,
    "tiktokContentDisclosure" BOOLEAN NOT NULL DEFAULT false,
    "tiktokBrandOrganic" BOOLEAN NOT NULL DEFAULT false,
    "tiktokBrandContent" BOOLEAN NOT NULL DEFAULT false,
    "tiktokIsAigc" BOOLEAN NOT NULL DEFAULT false,
    "tiktokComments" BOOLEAN NOT NULL DEFAULT true,
    "tiktokDuets" BOOLEAN NOT NULL DEFAULT true,
    "tiktokStitches" BOOLEAN NOT NULL DEFAULT true,
    "instagramShareToFeed" BOOLEAN NOT NULL DEFAULT true,
    "instagramComments" BOOLEAN NOT NULL DEFAULT true,
    "isTrialReel" BOOLEAN NOT NULL DEFAULT false,
    "altText" TEXT,
    "userTags" JSONB NOT NULL DEFAULT '[]',
    "subtitleTracks" JSONB NOT NULL DEFAULT '[]',
    "location" TEXT,
    "customMediaIds" TEXT[],
    "linkedGroupId" TEXT,
    "notifyDeviceIds" TEXT[],
    "pillarId" TEXT,

    CONSTRAINT "Post_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostMedia" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "mediaId" TEXT NOT NULL,
    "order" INTEGER NOT NULL DEFAULT 0,
    "customThumbnailUrl" TEXT,

    CONSTRAINT "PostMedia_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostHashtag" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "hashtagId" TEXT NOT NULL,

    CONSTRAINT "PostHashtag_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostProduct" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "productId" TEXT NOT NULL,

    CONSTRAINT "PostProduct_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Media" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "folderId" TEXT,
    "filename" TEXT NOT NULL,
    "mimeType" TEXT NOT NULL,
    "size" INTEGER NOT NULL,
    "width" INTEGER,
    "height" INTEGER,
    "duration" DOUBLE PRECISION,
    "url" TEXT NOT NULL,
    "thumbnailUrl" TEXT,
    "transcodedUrl" TEXT,
    "transcodeStatus" TEXT,
    "altText" TEXT,
    "tags" TEXT[],
    "aiTags" TEXT[],
    "aiTagStatus" TEXT,
    "aiTagError" TEXT,
    "contentHash" TEXT,
    "sourceMediaId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Media_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "MediaFolder" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "color" TEXT NOT NULL DEFAULT '#6B7280',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "MediaFolder_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AudioTrack" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT,
    "name" TEXT NOT NULL,
    "url" TEXT NOT NULL,
    "duration" DOUBLE PRECISION NOT NULL,
    "waveformData" TEXT,
    "isFeatured" BOOLEAN NOT NULL DEFAULT false,
    "category" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AudioTrack_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ContentPillar" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "color" TEXT NOT NULL DEFAULT '#D4A574',
    "icon" TEXT,
    "createdBySeb" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ContentPillar_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CaptionTemplate" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "caption" TEXT NOT NULL,
    "hashtags" TEXT[],
    "category" TEXT,
    "usageCount" INTEGER NOT NULL DEFAULT 0,
    "thumbnailUrl" TEXT,
    "mediaIds" TEXT[],
    "platforms" "Platform"[],
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "CaptionTemplate_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Hashtag" (
    "id" TEXT NOT NULL,
    "tag" TEXT NOT NULL,
    "isBanned" BOOLEAN NOT NULL DEFAULT false,
    "usageCount" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "Hashtag_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "HashtagCollection" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "hashtags" TEXT[],
    "usageCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "HashtagCollection_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "BrandVoice" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "samples" TEXT[],
    "toneProfile" JSONB,
    "guidelines" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "BrandVoice_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebReport" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "trigger" "SebReportTrigger" NOT NULL DEFAULT 'PROACTIVE',
    "status" "SebReportStatus" NOT NULL DEFAULT 'COMPLETED',
    "title" TEXT NOT NULL,
    "summary" TEXT NOT NULL,
    "overallScore" DOUBLE PRECISION,
    "scoreBreakdown" JSONB,
    "confidence" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "model" TEXT,
    "inputHash" TEXT,
    "dataStartDate" TIMESTAMP(3),
    "dataEndDate" TIMESTAMP(3),
    "generatedById" TEXT,
    "metadata" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebReport_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebRecommendation" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT,
    "reportId" TEXT,
    "platform" "Platform",
    "category" "SebRecommendationCategory" NOT NULL,
    "priority" "SebRecommendationPriority" NOT NULL DEFAULT 'MEDIUM',
    "status" "SebRecommendationStatus" NOT NULL DEFAULT 'NEW',
    "title" TEXT NOT NULL,
    "advice" TEXT NOT NULL,
    "rationale" TEXT,
    "evidence" JSONB,
    "citations" JSONB,
    "impactBaseline" JSONB,
    "impactResult" JSONB,
    "impactCheckedAt" TIMESTAMP(3),
    "confidence" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "dueAt" TIMESTAMP(3),
    "completedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebRecommendation_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebBrandKnowledge" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "websiteUrl" TEXT,
    "audience" TEXT,
    "positioning" TEXT,
    "products" TEXT,
    "offers" TEXT,
    "voiceRules" TEXT,
    "bannedTopics" TEXT,
    "learnedInsights" JSONB,
    "pendingInsights" JSONB,
    "websiteScanSummary" JSONB,
    "websiteScannedAt" TIMESTAMP(3),
    "updatedBySebAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebBrandKnowledge_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebChatSession" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "title" TEXT NOT NULL DEFAULT 'Seb chat',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebChatSession_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebChatMessage" (
    "id" TEXT NOT NULL,
    "sessionId" TEXT NOT NULL,
    "role" "SebChatRole" NOT NULL,
    "content" TEXT NOT NULL,
    "metadata" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SebChatMessage_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebPlatformKnowledge" (
    "id" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "title" TEXT NOT NULL,
    "content" TEXT NOT NULL,
    "sourceUrl" TEXT,
    "effectiveAt" TIMESTAMP(3),
    "expiresAt" TIMESTAMP(3),
    "confidence" DOUBLE PRECISION NOT NULL DEFAULT 0.8,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebPlatformKnowledge_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebMediaAnalysis" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "mediaId" TEXT NOT NULL,
    "mediaHash" TEXT,
    "model" TEXT,
    "frameCount" INTEGER NOT NULL DEFAULT 0,
    "ocrText" TEXT,
    "transcript" TEXT,
    "sceneSummary" TEXT,
    "analysis" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebMediaAnalysis_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SebExperiment" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "reportId" TEXT,
    "title" TEXT NOT NULL,
    "hypothesis" TEXT NOT NULL,
    "platform" "Platform",
    "metric" TEXT NOT NULL,
    "status" "SebExperimentStatus" NOT NULL DEFAULT 'PLANNED',
    "startAt" TIMESTAMP(3),
    "endAt" TIMESTAMP(3),
    "baseline" JSONB,
    "result" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SebExperiment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ShopConnection" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "catalogId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "syncStatus" "ShopSyncStatus" NOT NULL DEFAULT 'PENDING',
    "lastSyncAt" TIMESTAMP(3),
    "lastSyncError" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ShopConnection_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ProductTag" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "productId" TEXT,
    "platformProductId" TEXT NOT NULL,
    "productName" TEXT NOT NULL,
    "productPrice" DOUBLE PRECISION,
    "productCurrency" TEXT,
    "productImageUrl" TEXT,
    "mediaIndex" INTEGER NOT NULL DEFAULT 0,
    "positionX" DOUBLE PRECISION,
    "positionY" DOUBLE PRECISION,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ProductTag_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ProductCatalog" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "source" "CatalogSource" NOT NULL,
    "externalId" TEXT,
    "syncedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ProductCatalog_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Product" (
    "id" TEXT NOT NULL,
    "catalogId" TEXT NOT NULL,
    "externalId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "price" DOUBLE PRECISION NOT NULL,
    "currency" TEXT NOT NULL DEFAULT 'USD',
    "imageUrl" TEXT,
    "productUrl" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "instagramProductId" TEXT,
    "facebookProductId" TEXT,
    "pinterestProductId" TEXT,
    "tiktokProductId" TEXT,
    "youtubeProductId" TEXT,

    CONSTRAINT "Product_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishError" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "errorCode" TEXT NOT NULL,
    "errorRaw" TEXT NOT NULL,
    "errorHuman" TEXT NOT NULL,
    "suggestion" TEXT,
    "occurredAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PublishError_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Activity" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT,
    "userName" TEXT,
    "action" TEXT NOT NULL,
    "resourceType" TEXT NOT NULL,
    "resourceId" TEXT,
    "resourceName" TEXT NOT NULL,
    "details" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Activity_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Automation" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "trigger" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "message" TEXT NOT NULL,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "triggered" INTEGER NOT NULL DEFAULT 0,
    "delivered" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Automation_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Competitor" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "username" TEXT NOT NULL,
    "displayName" TEXT,
    "avatar" TEXT,
    "followers" INTEGER NOT NULL DEFAULT 0,
    "followerGrowth" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "avgEngagement" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "postsPerWeek" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "isVerified" BOOLEAN NOT NULL DEFAULT false,
    "lastSyncedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "engagementHistory" JSONB,
    "shareOfVoice" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "benchmarkScore" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "Competitor_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "VapidKeyPair" (
    "id" TEXT NOT NULL DEFAULT 'vapid_keys',
    "publicKey" TEXT NOT NULL,
    "privateKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "VapidKeyPair_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PushSubscription" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "endpoint" TEXT NOT NULL,
    "p256dh" TEXT NOT NULL,
    "auth" TEXT NOT NULL,
    "userAgent" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PushSubscription_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "NotificationDevice" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "label" TEXT NOT NULL,
    "pushSubscriptionId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "NotificationDevice_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "NotificationSettings" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "postPublished" BOOLEAN NOT NULL DEFAULT true,
    "postFailed" BOOLEAN NOT NULL DEFAULT true,
    "postReadyToPublish" BOOLEAN NOT NULL DEFAULT true,
    "tokenExpiring" BOOLEAN NOT NULL DEFAULT true,
    "weeklyDigest" BOOLEAN NOT NULL DEFAULT false,
    "newComment" BOOLEAN NOT NULL DEFAULT true,
    "newDM" BOOLEAN NOT NULL DEFAULT true,
    "newMention" BOOLEAN NOT NULL DEFAULT true,
    "newReview" BOOLEAN NOT NULL DEFAULT true,
    "listeningAlerts" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "NotificationSettings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Comment" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "postId" TEXT,
    "platformPostId" TEXT NOT NULL,
    "platformCommentId" TEXT NOT NULL,
    "authorId" TEXT NOT NULL,
    "authorUsername" TEXT NOT NULL,
    "authorAvatar" TEXT,
    "text" TEXT NOT NULL,
    "sentiment" TEXT,
    "isReplied" BOOLEAN NOT NULL DEFAULT false,
    "isHidden" BOOLEAN NOT NULL DEFAULT false,
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "assignedToId" TEXT,
    "labelIds" TEXT[],
    "parentId" TEXT,
    "likeCount" INTEGER NOT NULL DEFAULT 0,
    "replyCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Comment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Review" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "platformReviewId" TEXT NOT NULL,
    "authorName" TEXT NOT NULL,
    "authorAvatar" TEXT,
    "rating" INTEGER NOT NULL,
    "text" TEXT,
    "replyText" TEXT,
    "isReplied" BOOLEAN NOT NULL DEFAULT false,
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "platform" "Platform" NOT NULL,
    "reviewUrl" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Review_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Mention" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "platformPostId" TEXT NOT NULL,
    "authorId" TEXT NOT NULL,
    "authorUsername" TEXT NOT NULL,
    "authorAvatar" TEXT,
    "text" TEXT,
    "mediaUrl" TEXT,
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "assignedToId" TEXT,
    "labelIds" TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Mention_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SocialListeningMonitor" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "keywords" TEXT[],
    "matchMode" TEXT NOT NULL DEFAULT 'phrase',
    "alertsEnabled" BOOLEAN NOT NULL DEFAULT false,
    "alertCooldownMinutes" INTEGER NOT NULL DEFAULT 60,
    "alertsEnabledAt" TIMESTAMP(3),
    "nextAlertAt" TIMESTAMP(3),
    "excludedTerms" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "platforms" "Platform"[] DEFAULT ARRAY[]::"Platform"[],
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "lastSyncedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SocialListeningMonitor_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SocialListeningItem" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "monitorId" TEXT NOT NULL,
    "socialAccountId" TEXT,
    "platform" "Platform" NOT NULL,
    "sourceType" TEXT NOT NULL,
    "sourceId" TEXT NOT NULL,
    "externalUrl" TEXT,
    "authorName" TEXT,
    "authorAvatar" TEXT,
    "content" TEXT NOT NULL,
    "mediaUrl" TEXT,
    "sentiment" TEXT NOT NULL DEFAULT 'neutral',
    "isQuestion" BOOLEAN NOT NULL DEFAULT false,
    "alertPending" BOOLEAN NOT NULL DEFAULT false,
    "matchedKeywords" TEXT[],
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "occurredAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SocialListeningItem_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SocialListeningSource" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "url" TEXT NOT NULL,
    "sourceType" TEXT NOT NULL DEFAULT 'auto',
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "crawlDepth" INTEGER NOT NULL DEFAULT 0,
    "lastCrawledAt" TIMESTAMP(3),
    "lastError" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SocialListeningSource_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "DirectMessage" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "conversationId" TEXT NOT NULL,
    "platformMessageId" TEXT NOT NULL,
    "direction" TEXT NOT NULL,
    "senderId" TEXT NOT NULL,
    "senderUsername" TEXT NOT NULL,
    "senderAvatar" TEXT,
    "text" TEXT,
    "mediaUrl" TEXT,
    "mediaType" TEXT,
    "isRead" BOOLEAN NOT NULL DEFAULT false,
    "assignedToId" TEXT,
    "labelIds" TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "DirectMessage_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "InboxWorkflow" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "type" "InboxEntityType" NOT NULL,
    "entityId" TEXT NOT NULL,
    "status" "InboxWorkflowStatus" NOT NULL DEFAULT 'OPEN',
    "snoozedUntil" TIMESTAMP(3),
    "assignedToId" TEXT,
    "labelIds" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "InboxWorkflow_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "InboxNote" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "workflowId" TEXT NOT NULL,
    "authorId" TEXT NOT NULL,
    "authorName" TEXT NOT NULL,
    "requestId" UUID NOT NULL,
    "body" VARCHAR(5000) NOT NULL,
    "mentions" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "InboxNote_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "InboxActivity" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "workflowId" TEXT NOT NULL,
    "actorId" TEXT NOT NULL,
    "actorName" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "InboxActivity_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "InboxLabel" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "color" TEXT NOT NULL DEFAULT '#6B7280',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "InboxLabel_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SavedResponse" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "content" TEXT NOT NULL,
    "shortcut" TEXT,
    "category" TEXT,
    "usageCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "SavedResponse_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PlatformAnalytics" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "date" DATE NOT NULL,
    "followers" INTEGER NOT NULL DEFAULT 0,
    "followersChange" INTEGER NOT NULL DEFAULT 0,
    "following" INTEGER NOT NULL DEFAULT 0,
    "impressions" INTEGER NOT NULL DEFAULT 0,
    "reach" INTEGER NOT NULL DEFAULT 0,
    "engagementRate" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "profileViews" INTEGER NOT NULL DEFAULT 0,
    "websiteClicks" INTEGER NOT NULL DEFAULT 0,
    "emailClicks" INTEGER NOT NULL DEFAULT 0,
    "platformMetrics" JSONB,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PlatformAnalytics_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostAnalytics" (
    "id" TEXT NOT NULL,
    "postId" TEXT,
    "impressions" INTEGER NOT NULL DEFAULT 0,
    "reach" INTEGER NOT NULL DEFAULT 0,
    "likes" INTEGER NOT NULL DEFAULT 0,
    "comments" INTEGER NOT NULL DEFAULT 0,
    "shares" INTEGER NOT NULL DEFAULT 0,
    "saves" INTEGER NOT NULL DEFAULT 0,
    "clicks" INTEGER NOT NULL DEFAULT 0,
    "videoViews" INTEGER,
    "videoWatchTime" DOUBLE PRECISION,
    "avgWatchPercentage" DOUBLE PRECISION,
    "engagementRate" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "platformMetrics" JSONB,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PostAnalytics_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "DailyAnalyticsSnapshot" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "date" DATE NOT NULL,
    "likes" INTEGER NOT NULL DEFAULT 0,
    "comments" INTEGER NOT NULL DEFAULT 0,
    "shares" INTEGER NOT NULL DEFAULT 0,
    "saves" INTEGER NOT NULL DEFAULT 0,
    "clicks" INTEGER NOT NULL DEFAULT 0,
    "impressions" INTEGER NOT NULL DEFAULT 0,
    "reach" INTEGER NOT NULL DEFAULT 0,
    "videoViews" INTEGER NOT NULL DEFAULT 0,
    "followers" INTEGER NOT NULL DEFAULT 0,
    "followersChange" INTEGER NOT NULL DEFAULT 0,
    "engagementRate" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "postsPublished" INTEGER NOT NULL DEFAULT 0,
    "syncedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "DailyAnalyticsSnapshot_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "UtmTemplate" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "source" TEXT NOT NULL,
    "medium" TEXT NOT NULL,
    "campaign" TEXT,
    "content" TEXT,
    "term" TEXT,
    "usageCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "UtmTemplate_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ScheduledReport" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "schedule" TEXT NOT NULL,
    "recipients" TEXT[],
    "config" JSONB NOT NULL,
    "lastRunAt" TIMESTAMP(3),
    "nextRunAt" TIMESTAMP(3),
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "deliveryFormat" TEXT NOT NULL DEFAULT 'pdf',
    "shareToken" TEXT,
    "lastReportData" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ScheduledReport_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostComment" (
    "id" TEXT NOT NULL,
    "postId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "resolved" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PostComment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PostCommentReply" (
    "id" TEXT NOT NULL,
    "commentId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PostCommentReply_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ContentTimingPattern" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "contentSignature" TEXT NOT NULL,
    "bestDay" INTEGER NOT NULL,
    "bestHour" INTEGER NOT NULL,
    "avgEngagement" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "sampleSize" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ContentTimingPattern_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "HashtagTimingPattern" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "hashtag" TEXT NOT NULL,
    "bestDay" INTEGER NOT NULL,
    "bestHour" INTEGER NOT NULL,
    "avgEngagement" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "sampleSize" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "HashtagTimingPattern_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CompetitorPost" (
    "id" TEXT NOT NULL,
    "competitorId" TEXT NOT NULL,
    "platformId" TEXT,
    "postedAt" TIMESTAMP(3) NOT NULL,
    "caption" TEXT,
    "mediaType" TEXT,
    "engagement" INTEGER NOT NULL DEFAULT 0,
    "likes" INTEGER NOT NULL DEFAULT 0,
    "comments" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "CompetitorPost_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "DraftInteraction" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "postId" TEXT,
    "action" "DraftAction" NOT NULL,
    "platform" "Platform" NOT NULL,
    "postType" "PostType" NOT NULL DEFAULT 'FEED',
    "suggestedDay" INTEGER NOT NULL,
    "suggestedHour" INTEGER NOT NULL,
    "finalDay" INTEGER,
    "finalHour" INTEGER,
    "reason" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "DraftInteraction_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "EngagementPrediction" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "postType" "PostType" NOT NULL DEFAULT 'FEED',
    "day" INTEGER NOT NULL,
    "hour" INTEGER NOT NULL,
    "predictedScore" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "confidence" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "sampleSize" INTEGER NOT NULL DEFAULT 0,
    "lastUpdated" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "EngagementPrediction_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CalendarNote" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "createdById" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "date" TIMESTAMP(3) NOT NULL,
    "color" TEXT NOT NULL DEFAULT '#D4A574',
    "isPrivate" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "CalendarNote_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AudienceActivity" (
    "id" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "platform" "Platform" NOT NULL,
    "activityGrid" JSONB NOT NULL,
    "fetchedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AudienceActivity_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishingQueue" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "socialAccountId" TEXT NOT NULL,
    "label" TEXT NOT NULL DEFAULT '',
    "name" TEXT NOT NULL,
    "timezone" TEXT NOT NULL DEFAULT 'UTC',
    "enabled" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PublishingQueue_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishingQueueSlot" (
    "id" TEXT NOT NULL,
    "queueId" TEXT NOT NULL,
    "daysOfWeek" INTEGER[],
    "time" TEXT NOT NULL,
    "enabled" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PublishingQueueSlot_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PublishingQueueItem" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "queueId" TEXT,
    "bulkItemId" TEXT,
    "targetAccountId" TEXT,
    "postId" TEXT,
    "mode" "QueueFillMode" NOT NULL DEFAULT 'AVAILABLE',
    "status" "QueueItemStatus" NOT NULL DEFAULT 'PENDING',
    "slotId" TEXT,
    "scheduledAt" TIMESTAMP(3),
    "error" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "PublishingQueueItem_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "BulkUploadBatch" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "createdBy" TEXT,
    "kind" "BulkUploadKind" NOT NULL,
    "status" "BulkUploadStatus" NOT NULL DEFAULT 'PENDING',
    "socialAccountIds" TEXT[],
    "label" TEXT,
    "mode" "QueueFillMode" NOT NULL DEFAULT 'AVAILABLE',
    "pillarId" TEXT,
    "totalItems" INTEGER NOT NULL DEFAULT 0,
    "processedItems" INTEGER NOT NULL DEFAULT 0,
    "failedItems" INTEGER NOT NULL DEFAULT 0,
    "error" TEXT,
    "startedAt" TIMESTAMP(3),
    "completedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "BulkUploadBatch_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "BulkUploadItem" (
    "id" TEXT NOT NULL,
    "batchId" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "position" INTEGER NOT NULL,
    "caption" TEXT NOT NULL,
    "mediaId" TEXT,
    "requiresMedia" BOOLEAN NOT NULL DEFAULT false,
    "sourceName" TEXT,
    "status" "BulkUploadItemStatus" NOT NULL DEFAULT 'PENDING',
    "error" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "BulkUploadItem_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "User_email_key" ON "User"("email");

-- CreateIndex
CREATE INDEX "ProcessedWebhookEvent_processedAt_idx" ON "ProcessedWebhookEvent"("processedAt");

-- CreateIndex
CREATE INDEX "IncomingWebhook_runAt_idx" ON "IncomingWebhook"("runAt");

-- CreateIndex
CREATE INDEX "IncomingWebhook_expiresAt_idx" ON "IncomingWebhook"("expiresAt");

-- CreateIndex
CREATE UNIQUE INDEX "Account_provider_providerAccountId_key" ON "Account"("provider", "providerAccountId");

-- CreateIndex
CREATE UNIQUE INDEX "Session_sessionToken_key" ON "Session"("sessionToken");

-- CreateIndex
CREATE UNIQUE INDEX "VerificationToken_token_key" ON "VerificationToken"("token");

-- CreateIndex
CREATE UNIQUE INDEX "VerificationToken_identifier_token_key" ON "VerificationToken"("identifier", "token");

-- CreateIndex
CREATE UNIQUE INDEX "Organization_slug_key" ON "Organization"("slug");

-- CreateIndex
CREATE UNIQUE INDEX "Organization_stripeCustomerId_key" ON "Organization"("stripeCustomerId");

-- CreateIndex
CREATE INDEX "Organization_tier_idx" ON "Organization"("tier");

-- CreateIndex
CREATE UNIQUE INDEX "PublishingApiKey_keyHash_key" ON "PublishingApiKey"("keyHash");

-- CreateIndex
CREATE INDEX "PublishingApiKey_organizationId_idx" ON "PublishingApiKey"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "PublishingRequest_organizationId_requestId_key" ON "PublishingRequest"("organizationId", "requestId");

-- CreateIndex
CREATE INDEX "OrganizationMember_userId_idx" ON "OrganizationMember"("userId");

-- CreateIndex
CREATE INDEX "OrganizationMember_customRoleId_idx" ON "OrganizationMember"("customRoleId");

-- CreateIndex
CREATE UNIQUE INDEX "OrganizationMember_organizationId_userId_key" ON "OrganizationMember"("organizationId", "userId");

-- CreateIndex
CREATE INDEX "Notification_organizationId_isRead_idx" ON "Notification"("organizationId", "isRead");

-- CreateIndex
CREATE INDEX "Notification_userId_isRead_idx" ON "Notification"("userId", "isRead");

-- CreateIndex
CREATE INDEX "Notification_createdAt_idx" ON "Notification"("createdAt");

-- CreateIndex
CREATE INDEX "SyncedDraft_organizationId_updatedAt_idx" ON "SyncedDraft"("organizationId", "updatedAt");

-- CreateIndex
CREATE INDEX "SyncedDraft_userId_updatedAt_idx" ON "SyncedDraft"("userId", "updatedAt");

-- CreateIndex
CREATE INDEX "AuditLog_actorId_idx" ON "AuditLog"("actorId");

-- CreateIndex
CREATE INDEX "AuditLog_targetId_idx" ON "AuditLog"("targetId");

-- CreateIndex
CREATE INDEX "AuditLog_action_idx" ON "AuditLog"("action");

-- CreateIndex
CREATE INDEX "AuditLog_createdAt_idx" ON "AuditLog"("createdAt");

-- CreateIndex
CREATE UNIQUE INDEX "GlobalPlatformCredential_platform_key" ON "GlobalPlatformCredential"("platform");

-- CreateIndex
CREATE UNIQUE INDEX "Permission_code_key" ON "Permission"("code");

-- CreateIndex
CREATE INDEX "Permission_category_idx" ON "Permission"("category");

-- CreateIndex
CREATE INDEX "CustomRole_organizationId_idx" ON "CustomRole"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "CustomRole_organizationId_name_key" ON "CustomRole"("organizationId", "name");

-- CreateIndex
CREATE UNIQUE INDEX "RolePermission_customRoleId_permissionId_key" ON "RolePermission"("customRoleId", "permissionId");

-- CreateIndex
CREATE INDEX "SocialAccount_organizationId_idx" ON "SocialAccount"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "SocialAccount_organizationId_platform_platformId_key" ON "SocialAccount"("organizationId", "platform", "platformId");

-- CreateIndex
CREATE UNIQUE INDEX "PinterestBoardCache_socialAccountId_key" ON "PinterestBoardCache"("socialAccountId");

-- CreateIndex
CREATE INDEX "PinterestBoardCache_expiresAt_idx" ON "PinterestBoardCache"("expiresAt");

-- CreateIndex
CREATE INDEX "Post_organizationId_status_idx" ON "Post"("organizationId", "status");

-- CreateIndex
CREATE INDEX "Post_organizationId_scheduledAt_idx" ON "Post"("organizationId", "scheduledAt");

-- CreateIndex
CREATE INDEX "Post_organizationId_publishedAt_idx" ON "Post"("organizationId", "publishedAt");

-- CreateIndex
CREATE INDEX "Post_organizationId_status_scheduledAt_idx" ON "Post"("organizationId", "status", "scheduledAt");

-- CreateIndex
CREATE INDEX "Post_linkedGroupId_idx" ON "Post"("linkedGroupId");

-- CreateIndex
CREATE INDEX "Post_socialAccountId_idx" ON "Post"("socialAccountId");

-- CreateIndex
CREATE UNIQUE INDEX "Post_organizationId_externalId_key" ON "Post"("organizationId", "externalId");

-- CreateIndex
CREATE UNIQUE INDEX "PostMedia_postId_mediaId_key" ON "PostMedia"("postId", "mediaId");

-- CreateIndex
CREATE UNIQUE INDEX "PostHashtag_postId_hashtagId_key" ON "PostHashtag"("postId", "hashtagId");

-- CreateIndex
CREATE UNIQUE INDEX "PostProduct_postId_productId_key" ON "PostProduct"("postId", "productId");

-- CreateIndex
CREATE INDEX "Media_organizationId_createdAt_idx" ON "Media"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "Media_organizationId_contentHash_idx" ON "Media"("organizationId", "contentHash");

-- CreateIndex
CREATE INDEX "Media_sourceMediaId_idx" ON "Media"("sourceMediaId");

-- CreateIndex
CREATE INDEX "Media_folderId_idx" ON "Media"("folderId");

-- CreateIndex
CREATE INDEX "MediaFolder_organizationId_idx" ON "MediaFolder"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "MediaFolder_organizationId_name_key" ON "MediaFolder"("organizationId", "name");

-- CreateIndex
CREATE INDEX "AudioTrack_organizationId_idx" ON "AudioTrack"("organizationId");

-- CreateIndex
CREATE INDEX "AudioTrack_isFeatured_idx" ON "AudioTrack"("isFeatured");

-- CreateIndex
CREATE UNIQUE INDEX "ContentPillar_organizationId_name_key" ON "ContentPillar"("organizationId", "name");

-- CreateIndex
CREATE INDEX "CaptionTemplate_organizationId_idx" ON "CaptionTemplate"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "CaptionTemplate_organizationId_name_key" ON "CaptionTemplate"("organizationId", "name");

-- CreateIndex
CREATE UNIQUE INDEX "Hashtag_tag_key" ON "Hashtag"("tag");

-- CreateIndex
CREATE INDEX "HashtagCollection_organizationId_idx" ON "HashtagCollection"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "HashtagCollection_organizationId_name_key" ON "HashtagCollection"("organizationId", "name");

-- CreateIndex
CREATE UNIQUE INDEX "BrandVoice_organizationId_key" ON "BrandVoice"("organizationId");

-- CreateIndex
CREATE INDEX "SebReport_organizationId_createdAt_idx" ON "SebReport"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "SebReport_organizationId_status_idx" ON "SebReport"("organizationId", "status");

-- CreateIndex
CREATE INDEX "SebRecommendation_organizationId_status_idx" ON "SebRecommendation"("organizationId", "status");

-- CreateIndex
CREATE INDEX "SebRecommendation_organizationId_socialAccountId_status_idx" ON "SebRecommendation"("organizationId", "socialAccountId", "status");

-- CreateIndex
CREATE INDEX "SebRecommendation_organizationId_platform_idx" ON "SebRecommendation"("organizationId", "platform");

-- CreateIndex
CREATE INDEX "SebRecommendation_reportId_idx" ON "SebRecommendation"("reportId");

-- CreateIndex
CREATE UNIQUE INDEX "SebBrandKnowledge_organizationId_key" ON "SebBrandKnowledge"("organizationId");

-- CreateIndex
CREATE INDEX "SebChatSession_organizationId_updatedAt_idx" ON "SebChatSession"("organizationId", "updatedAt");

-- CreateIndex
CREATE INDEX "SebChatSession_userId_idx" ON "SebChatSession"("userId");

-- CreateIndex
CREATE INDEX "SebChatMessage_sessionId_createdAt_idx" ON "SebChatMessage"("sessionId", "createdAt");

-- CreateIndex
CREATE INDEX "SebPlatformKnowledge_platform_isActive_idx" ON "SebPlatformKnowledge"("platform", "isActive");

-- CreateIndex
CREATE INDEX "SebMediaAnalysis_organizationId_idx" ON "SebMediaAnalysis"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "SebMediaAnalysis_mediaId_mediaHash_key" ON "SebMediaAnalysis"("mediaId", "mediaHash");

-- CreateIndex
CREATE INDEX "SebExperiment_organizationId_status_idx" ON "SebExperiment"("organizationId", "status");

-- CreateIndex
CREATE INDEX "SebExperiment_reportId_idx" ON "SebExperiment"("reportId");

-- CreateIndex
CREATE INDEX "ShopConnection_organizationId_idx" ON "ShopConnection"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "ShopConnection_organizationId_platform_key" ON "ShopConnection"("organizationId", "platform");

-- CreateIndex
CREATE INDEX "ProductTag_postId_idx" ON "ProductTag"("postId");

-- CreateIndex
CREATE INDEX "ProductTag_productId_idx" ON "ProductTag"("productId");

-- CreateIndex
CREATE UNIQUE INDEX "ProductCatalog_organizationId_key" ON "ProductCatalog"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "Product_catalogId_externalId_key" ON "Product"("catalogId", "externalId");

-- CreateIndex
CREATE INDEX "PublishError_postId_idx" ON "PublishError"("postId");

-- CreateIndex
CREATE INDEX "Activity_organizationId_createdAt_idx" ON "Activity"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "Automation_organizationId_idx" ON "Automation"("organizationId");

-- CreateIndex
CREATE INDEX "Competitor_organizationId_idx" ON "Competitor"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "Competitor_organizationId_platform_username_key" ON "Competitor"("organizationId", "platform", "username");

-- CreateIndex
CREATE INDEX "PushSubscription_organizationId_idx" ON "PushSubscription"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "PushSubscription_userId_endpoint_key" ON "PushSubscription"("userId", "endpoint");

-- CreateIndex
CREATE UNIQUE INDEX "NotificationDevice_pushSubscriptionId_key" ON "NotificationDevice"("pushSubscriptionId");

-- CreateIndex
CREATE INDEX "NotificationDevice_organizationId_idx" ON "NotificationDevice"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "NotificationDevice_organizationId_label_key" ON "NotificationDevice"("organizationId", "label");

-- CreateIndex
CREATE INDEX "NotificationSettings_userId_idx" ON "NotificationSettings"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "NotificationSettings_organizationId_userId_key" ON "NotificationSettings"("organizationId", "userId");

-- CreateIndex
CREATE INDEX "Comment_organizationId_createdAt_idx" ON "Comment"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "Comment_organizationId_isRead_createdAt_idx" ON "Comment"("organizationId", "isRead", "createdAt");

-- CreateIndex
CREATE INDEX "Comment_socialAccountId_idx" ON "Comment"("socialAccountId");

-- CreateIndex
CREATE INDEX "Comment_postId_idx" ON "Comment"("postId");

-- CreateIndex
CREATE UNIQUE INDEX "Comment_socialAccountId_platformCommentId_key" ON "Comment"("socialAccountId", "platformCommentId");

-- CreateIndex
CREATE INDEX "Review_organizationId_createdAt_idx" ON "Review"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "Review_socialAccountId_idx" ON "Review"("socialAccountId");

-- CreateIndex
CREATE UNIQUE INDEX "Review_socialAccountId_platformReviewId_key" ON "Review"("socialAccountId", "platformReviewId");

-- CreateIndex
CREATE INDEX "Mention_organizationId_isRead_idx" ON "Mention"("organizationId", "isRead");

-- CreateIndex
CREATE INDEX "Mention_organizationId_isRead_createdAt_idx" ON "Mention"("organizationId", "isRead", "createdAt");

-- CreateIndex
CREATE INDEX "Mention_socialAccountId_idx" ON "Mention"("socialAccountId");

-- CreateIndex
CREATE UNIQUE INDEX "Mention_socialAccountId_platformPostId_type_key" ON "Mention"("socialAccountId", "platformPostId", "type");

-- CreateIndex
CREATE INDEX "SocialListeningMonitor_organizationId_isActive_idx" ON "SocialListeningMonitor"("organizationId", "isActive");

-- CreateIndex
CREATE INDEX "SocialListeningItem_organizationId_occurredAt_idx" ON "SocialListeningItem"("organizationId", "occurredAt");

-- CreateIndex
CREATE INDEX "SocialListeningItem_organizationId_sentiment_idx" ON "SocialListeningItem"("organizationId", "sentiment");

-- CreateIndex
CREATE INDEX "SocialListeningItem_monitorId_occurredAt_idx" ON "SocialListeningItem"("monitorId", "occurredAt");

-- CreateIndex
CREATE INDEX "SocialListeningItem_organizationId_monitorId_alertPending_idx" ON "SocialListeningItem"("organizationId", "monitorId", "alertPending");

-- CreateIndex
CREATE INDEX "SocialListeningItem_organizationId_isQuestion_idx" ON "SocialListeningItem"("organizationId", "isQuestion");

-- CreateIndex
CREATE UNIQUE INDEX "SocialListeningItem_monitorId_sourceType_sourceId_key" ON "SocialListeningItem"("monitorId", "sourceType", "sourceId");

-- CreateIndex
CREATE INDEX "SocialListeningSource_organizationId_isActive_idx" ON "SocialListeningSource"("organizationId", "isActive");

-- CreateIndex
CREATE INDEX "DirectMessage_organizationId_createdAt_idx" ON "DirectMessage"("organizationId", "createdAt");

-- CreateIndex
CREATE INDEX "DirectMessage_socialAccountId_conversationId_idx" ON "DirectMessage"("socialAccountId", "conversationId");

-- CreateIndex
CREATE INDEX "DirectMessage_conversationId_idx" ON "DirectMessage"("conversationId");

-- CreateIndex
CREATE UNIQUE INDEX "DirectMessage_socialAccountId_platformMessageId_key" ON "DirectMessage"("socialAccountId", "platformMessageId");

-- CreateIndex
CREATE INDEX "InboxWorkflow_organizationId_status_snoozedUntil_idx" ON "InboxWorkflow"("organizationId", "status", "snoozedUntil");

-- CreateIndex
CREATE INDEX "InboxWorkflow_organizationId_assignedToId_idx" ON "InboxWorkflow"("organizationId", "assignedToId");

-- CreateIndex
CREATE INDEX "InboxWorkflow_socialAccountId_idx" ON "InboxWorkflow"("socialAccountId");

-- CreateIndex
CREATE UNIQUE INDEX "InboxWorkflow_id_organizationId_key" ON "InboxWorkflow"("id", "organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "InboxWorkflow_organizationId_type_entityId_socialAccountId_key" ON "InboxWorkflow"("organizationId", "type", "entityId", "socialAccountId");

-- CreateIndex
CREATE INDEX "InboxNote_organizationId_workflowId_createdAt_id_idx" ON "InboxNote"("organizationId", "workflowId", "createdAt", "id");

-- CreateIndex
CREATE UNIQUE INDEX "InboxNote_workflowId_authorId_requestId_key" ON "InboxNote"("workflowId", "authorId", "requestId");

-- CreateIndex
CREATE INDEX "InboxActivity_organizationId_workflowId_createdAt_id_idx" ON "InboxActivity"("organizationId", "workflowId", "createdAt", "id");

-- CreateIndex
CREATE INDEX "InboxLabel_organizationId_idx" ON "InboxLabel"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "InboxLabel_organizationId_name_key" ON "InboxLabel"("organizationId", "name");

-- CreateIndex
CREATE INDEX "SavedResponse_organizationId_idx" ON "SavedResponse"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "SavedResponse_organizationId_name_key" ON "SavedResponse"("organizationId", "name");

-- CreateIndex
CREATE UNIQUE INDEX "SavedResponse_organizationId_shortcut_key" ON "SavedResponse"("organizationId", "shortcut");

-- CreateIndex
CREATE INDEX "PlatformAnalytics_organizationId_date_idx" ON "PlatformAnalytics"("organizationId", "date");

-- CreateIndex
CREATE INDEX "PlatformAnalytics_socialAccountId_date_idx" ON "PlatformAnalytics"("socialAccountId", "date");

-- CreateIndex
CREATE UNIQUE INDEX "PlatformAnalytics_socialAccountId_date_key" ON "PlatformAnalytics"("socialAccountId", "date");

-- CreateIndex
CREATE UNIQUE INDEX "PostAnalytics_postId_key" ON "PostAnalytics"("postId");

-- CreateIndex
CREATE INDEX "PostAnalytics_postId_idx" ON "PostAnalytics"("postId");

-- CreateIndex
CREATE INDEX "DailyAnalyticsSnapshot_organizationId_date_idx" ON "DailyAnalyticsSnapshot"("organizationId", "date");

-- CreateIndex
CREATE UNIQUE INDEX "DailyAnalyticsSnapshot_organizationId_platform_date_key" ON "DailyAnalyticsSnapshot"("organizationId", "platform", "date");

-- CreateIndex
CREATE INDEX "UtmTemplate_organizationId_idx" ON "UtmTemplate"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "UtmTemplate_organizationId_name_key" ON "UtmTemplate"("organizationId", "name");

-- CreateIndex
CREATE UNIQUE INDEX "ScheduledReport_shareToken_key" ON "ScheduledReport"("shareToken");

-- CreateIndex
CREATE INDEX "ScheduledReport_organizationId_idx" ON "ScheduledReport"("organizationId");

-- CreateIndex
CREATE INDEX "ScheduledReport_nextRunAt_idx" ON "ScheduledReport"("nextRunAt");

-- CreateIndex
CREATE INDEX "PostComment_postId_idx" ON "PostComment"("postId");

-- CreateIndex
CREATE INDEX "PostComment_userId_idx" ON "PostComment"("userId");

-- CreateIndex
CREATE INDEX "PostCommentReply_commentId_idx" ON "PostCommentReply"("commentId");

-- CreateIndex
CREATE INDEX "ContentTimingPattern_organizationId_idx" ON "ContentTimingPattern"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "ContentTimingPattern_organizationId_platform_contentSignatu_key" ON "ContentTimingPattern"("organizationId", "platform", "contentSignature");

-- CreateIndex
CREATE INDEX "HashtagTimingPattern_organizationId_idx" ON "HashtagTimingPattern"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "HashtagTimingPattern_organizationId_platform_hashtag_key" ON "HashtagTimingPattern"("organizationId", "platform", "hashtag");

-- CreateIndex
CREATE INDEX "CompetitorPost_competitorId_idx" ON "CompetitorPost"("competitorId");

-- CreateIndex
CREATE INDEX "CompetitorPost_postedAt_idx" ON "CompetitorPost"("postedAt");

-- CreateIndex
CREATE UNIQUE INDEX "CompetitorPost_competitorId_platformId_key" ON "CompetitorPost"("competitorId", "platformId");

-- CreateIndex
CREATE INDEX "DraftInteraction_organizationId_idx" ON "DraftInteraction"("organizationId");

-- CreateIndex
CREATE INDEX "DraftInteraction_action_idx" ON "DraftInteraction"("action");

-- CreateIndex
CREATE INDEX "DraftInteraction_platform_postType_idx" ON "DraftInteraction"("platform", "postType");

-- CreateIndex
CREATE INDEX "EngagementPrediction_organizationId_idx" ON "EngagementPrediction"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "EngagementPrediction_organizationId_platform_postType_day_h_key" ON "EngagementPrediction"("organizationId", "platform", "postType", "day", "hour");

-- CreateIndex
CREATE INDEX "CalendarNote_organizationId_date_idx" ON "CalendarNote"("organizationId", "date");

-- CreateIndex
CREATE INDEX "CalendarNote_createdById_idx" ON "CalendarNote"("createdById");

-- CreateIndex
CREATE UNIQUE INDEX "AudienceActivity_socialAccountId_key" ON "AudienceActivity"("socialAccountId");

-- CreateIndex
CREATE INDEX "PublishingQueue_organizationId_idx" ON "PublishingQueue"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "PublishingQueue_socialAccountId_label_key" ON "PublishingQueue"("socialAccountId", "label");

-- CreateIndex
CREATE INDEX "PublishingQueueSlot_queueId_idx" ON "PublishingQueueSlot"("queueId");

-- CreateIndex
CREATE UNIQUE INDEX "PublishingQueueItem_postId_key" ON "PublishingQueueItem"("postId");

-- CreateIndex
CREATE INDEX "PublishingQueueItem_queueId_status_scheduledAt_idx" ON "PublishingQueueItem"("queueId", "status", "scheduledAt");

-- CreateIndex
CREATE INDEX "PublishingQueueItem_organizationId_status_idx" ON "PublishingQueueItem"("organizationId", "status");

-- CreateIndex
CREATE INDEX "PublishingQueueItem_bulkItemId_idx" ON "PublishingQueueItem"("bulkItemId");

-- CreateIndex
CREATE UNIQUE INDEX "PublishingQueueItem_bulkItemId_targetAccountId_key" ON "PublishingQueueItem"("bulkItemId", "targetAccountId");

-- CreateIndex
CREATE INDEX "BulkUploadBatch_organizationId_status_createdAt_idx" ON "BulkUploadBatch"("organizationId", "status", "createdAt");

-- CreateIndex
CREATE INDEX "BulkUploadItem_batchId_status_idx" ON "BulkUploadItem"("batchId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "BulkUploadItem_batchId_position_key" ON "BulkUploadItem"("batchId", "position");

-- AddForeignKey
ALTER TABLE "Account" ADD CONSTRAINT "Account_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Session" ADD CONSTRAINT "Session_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingApiKey" ADD CONSTRAINT "PublishingApiKey_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingApiKey" ADD CONSTRAINT "PublishingApiKey_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingRequest" ADD CONSTRAINT "PublishingRequest_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "OrganizationMember" ADD CONSTRAINT "OrganizationMember_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "OrganizationMember" ADD CONSTRAINT "OrganizationMember_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "OrganizationMember" ADD CONSTRAINT "OrganizationMember_customRoleId_fkey" FOREIGN KEY ("customRoleId") REFERENCES "CustomRole"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SyncedDraft" ADD CONSTRAINT "SyncedDraft_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CustomRole" ADD CONSTRAINT "CustomRole_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "RolePermission" ADD CONSTRAINT "RolePermission_customRoleId_fkey" FOREIGN KEY ("customRoleId") REFERENCES "CustomRole"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "RolePermission" ADD CONSTRAINT "RolePermission_permissionId_fkey" FOREIGN KEY ("permissionId") REFERENCES "Permission"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialAccount" ADD CONSTRAINT "SocialAccount_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PinterestBoardCache" ADD CONSTRAINT "PinterestBoardCache_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Post" ADD CONSTRAINT "Post_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Post" ADD CONSTRAINT "Post_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Post" ADD CONSTRAINT "Post_pillarId_fkey" FOREIGN KEY ("pillarId") REFERENCES "ContentPillar"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostMedia" ADD CONSTRAINT "PostMedia_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostMedia" ADD CONSTRAINT "PostMedia_mediaId_fkey" FOREIGN KEY ("mediaId") REFERENCES "Media"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostHashtag" ADD CONSTRAINT "PostHashtag_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostHashtag" ADD CONSTRAINT "PostHashtag_hashtagId_fkey" FOREIGN KEY ("hashtagId") REFERENCES "Hashtag"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostProduct" ADD CONSTRAINT "PostProduct_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostProduct" ADD CONSTRAINT "PostProduct_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Media" ADD CONSTRAINT "Media_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Media" ADD CONSTRAINT "Media_folderId_fkey" FOREIGN KEY ("folderId") REFERENCES "MediaFolder"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Media" ADD CONSTRAINT "Media_sourceMediaId_fkey" FOREIGN KEY ("sourceMediaId") REFERENCES "Media"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "MediaFolder" ADD CONSTRAINT "MediaFolder_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AudioTrack" ADD CONSTRAINT "AudioTrack_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ContentPillar" ADD CONSTRAINT "ContentPillar_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CaptionTemplate" ADD CONSTRAINT "CaptionTemplate_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "HashtagCollection" ADD CONSTRAINT "HashtagCollection_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BrandVoice" ADD CONSTRAINT "BrandVoice_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebReport" ADD CONSTRAINT "SebReport_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebRecommendation" ADD CONSTRAINT "SebRecommendation_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebRecommendation" ADD CONSTRAINT "SebRecommendation_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebRecommendation" ADD CONSTRAINT "SebRecommendation_reportId_fkey" FOREIGN KEY ("reportId") REFERENCES "SebReport"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebBrandKnowledge" ADD CONSTRAINT "SebBrandKnowledge_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebChatSession" ADD CONSTRAINT "SebChatSession_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebChatMessage" ADD CONSTRAINT "SebChatMessage_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "SebChatSession"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebMediaAnalysis" ADD CONSTRAINT "SebMediaAnalysis_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebMediaAnalysis" ADD CONSTRAINT "SebMediaAnalysis_mediaId_fkey" FOREIGN KEY ("mediaId") REFERENCES "Media"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebExperiment" ADD CONSTRAINT "SebExperiment_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SebExperiment" ADD CONSTRAINT "SebExperiment_reportId_fkey" FOREIGN KEY ("reportId") REFERENCES "SebReport"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ShopConnection" ADD CONSTRAINT "ShopConnection_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProductTag" ADD CONSTRAINT "ProductTag_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProductTag" ADD CONSTRAINT "ProductTag_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProductCatalog" ADD CONSTRAINT "ProductCatalog_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Product" ADD CONSTRAINT "Product_catalogId_fkey" FOREIGN KEY ("catalogId") REFERENCES "ProductCatalog"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishError" ADD CONSTRAINT "PublishError_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Activity" ADD CONSTRAINT "Activity_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Automation" ADD CONSTRAINT "Automation_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Competitor" ADD CONSTRAINT "Competitor_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PushSubscription" ADD CONSTRAINT "PushSubscription_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "NotificationDevice" ADD CONSTRAINT "NotificationDevice_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "NotificationDevice" ADD CONSTRAINT "NotificationDevice_pushSubscriptionId_fkey" FOREIGN KEY ("pushSubscriptionId") REFERENCES "PushSubscription"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Comment" ADD CONSTRAINT "Comment_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Comment" ADD CONSTRAINT "Comment_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Comment" ADD CONSTRAINT "Comment_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Comment" ADD CONSTRAINT "Comment_parentId_fkey" FOREIGN KEY ("parentId") REFERENCES "Comment"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Review" ADD CONSTRAINT "Review_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Review" ADD CONSTRAINT "Review_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Mention" ADD CONSTRAINT "Mention_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Mention" ADD CONSTRAINT "Mention_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialListeningMonitor" ADD CONSTRAINT "SocialListeningMonitor_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialListeningItem" ADD CONSTRAINT "SocialListeningItem_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialListeningItem" ADD CONSTRAINT "SocialListeningItem_monitorId_fkey" FOREIGN KEY ("monitorId") REFERENCES "SocialListeningMonitor"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialListeningItem" ADD CONSTRAINT "SocialListeningItem_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SocialListeningSource" ADD CONSTRAINT "SocialListeningSource_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DirectMessage" ADD CONSTRAINT "DirectMessage_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DirectMessage" ADD CONSTRAINT "DirectMessage_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "InboxWorkflow" ADD CONSTRAINT "InboxWorkflow_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "InboxWorkflow" ADD CONSTRAINT "InboxWorkflow_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "InboxNote" ADD CONSTRAINT "InboxNote_workflowId_organizationId_fkey" FOREIGN KEY ("workflowId", "organizationId") REFERENCES "InboxWorkflow"("id", "organizationId") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "InboxActivity" ADD CONSTRAINT "InboxActivity_workflowId_organizationId_fkey" FOREIGN KEY ("workflowId", "organizationId") REFERENCES "InboxWorkflow"("id", "organizationId") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "InboxLabel" ADD CONSTRAINT "InboxLabel_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SavedResponse" ADD CONSTRAINT "SavedResponse_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PlatformAnalytics" ADD CONSTRAINT "PlatformAnalytics_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PlatformAnalytics" ADD CONSTRAINT "PlatformAnalytics_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostAnalytics" ADD CONSTRAINT "PostAnalytics_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DailyAnalyticsSnapshot" ADD CONSTRAINT "DailyAnalyticsSnapshot_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "UtmTemplate" ADD CONSTRAINT "UtmTemplate_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ScheduledReport" ADD CONSTRAINT "ScheduledReport_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostComment" ADD CONSTRAINT "PostComment_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PostCommentReply" ADD CONSTRAINT "PostCommentReply_commentId_fkey" FOREIGN KEY ("commentId") REFERENCES "PostComment"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ContentTimingPattern" ADD CONSTRAINT "ContentTimingPattern_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "HashtagTimingPattern" ADD CONSTRAINT "HashtagTimingPattern_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CompetitorPost" ADD CONSTRAINT "CompetitorPost_competitorId_fkey" FOREIGN KEY ("competitorId") REFERENCES "Competitor"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DraftInteraction" ADD CONSTRAINT "DraftInteraction_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DraftInteraction" ADD CONSTRAINT "DraftInteraction_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EngagementPrediction" ADD CONSTRAINT "EngagementPrediction_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CalendarNote" ADD CONSTRAINT "CalendarNote_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AudienceActivity" ADD CONSTRAINT "AudienceActivity_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueue" ADD CONSTRAINT "PublishingQueue_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueue" ADD CONSTRAINT "PublishingQueue_socialAccountId_fkey" FOREIGN KEY ("socialAccountId") REFERENCES "SocialAccount"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueueSlot" ADD CONSTRAINT "PublishingQueueSlot_queueId_fkey" FOREIGN KEY ("queueId") REFERENCES "PublishingQueue"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueueItem" ADD CONSTRAINT "PublishingQueueItem_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueueItem" ADD CONSTRAINT "PublishingQueueItem_queueId_fkey" FOREIGN KEY ("queueId") REFERENCES "PublishingQueue"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueueItem" ADD CONSTRAINT "PublishingQueueItem_postId_fkey" FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PublishingQueueItem" ADD CONSTRAINT "PublishingQueueItem_bulkItemId_fkey" FOREIGN KEY ("bulkItemId") REFERENCES "BulkUploadItem"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BulkUploadBatch" ADD CONSTRAINT "BulkUploadBatch_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "Organization"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BulkUploadBatch" ADD CONSTRAINT "BulkUploadBatch_pillarId_fkey" FOREIGN KEY ("pillarId") REFERENCES "ContentPillar"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BulkUploadItem" ADD CONSTRAINT "BulkUploadItem_batchId_fkey" FOREIGN KEY ("batchId") REFERENCES "BulkUploadBatch"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BulkUploadItem" ADD CONSTRAINT "BulkUploadItem_mediaId_fkey" FOREIGN KEY ("mediaId") REFERENCES "Media"("id") ON DELETE SET NULL ON UPDATE CASCADE;

