export type ESimCategory = 'local' | 'regional' | 'global';

export type NumberCapability = 'smsOnly' | 'voiceOnly' | 'smsAndVoice';

export type NumberType = 'mobile' | 'local' | 'tollFree';

export type RentalBillingPeriod = 'daily' | 'weekly' | 'monthly' | 'quarterly' | 'annual';

export interface ESimProvisionResult {
  orderId: string;
  iccid: string;
  smdpAddress: string;
  activationCode: string;
  qrCodeData: string;
  provider: string;
  expiresAt: string;
}

export interface AvailableNumberDto {
  id: string;
  phoneNumber: string;
  countryCode: string;
  countryName: string;
  numberType: NumberType;
  capability: NumberCapability;
  provider: string;
  monthlyPrice: number;
  providerMonthlyCost: number;
  requiresIdentityVerification: boolean;
}

export interface SmsSendDto {
  userId: string;
  conversationId: string;
  fromNumber: string;
  toNumber: string;
  text: string;
}

export interface CallInitiateDto {
  userId: string;
  fromNumber: string;
  toNumber: string;
  contactName?: string;
}

