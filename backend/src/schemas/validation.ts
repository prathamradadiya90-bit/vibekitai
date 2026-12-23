import { z } from 'zod';

export const WritingLanguageSchema = z.enum([
  'Afrikaans',
  'Albanian',
  'Amharic',
  'Arabic',
  'Armenian',
  'Assamese',
  'Azerbaijani',
  'Belarusian',
  'Bengali',
  'Bhojpuri',
  'Bosnian',
  'Bulgarian',
  'Burmese',
  'Cantonese',
  'Catalan',
  'Cebuano',
  'Chinese (Simplified)',
  'Chinese (Traditional)',
  'Croatian',
  'Czech',
  'Danish',
  'Dutch',
  'English',
  'Estonian',
  'Filipino',
  'Finnish',
  'French',
  'German',
  'Greek',
  'Gujarati',
  'Gujlish',
  'Haitian Creole',
  'Hausa',
  'Hebrew',
  'Hindi',
  'Hinglish',
  'Hungarian',
  'Igbo',
  'Indonesian',
  'Italian',
  'Japanese',
  'Javanese',
  'Kannada',
  'Kazakh',
  'Khmer',
  'Kinyarwanda',
  'Korean',
  'Kurdish',
  'Kyrgyz',
  'Lao',
  'Latvian',
  'Lithuanian',
  'Macedonian',
  'Maithili',
  'Malagasy',
  'Malay',
  'Malayalam',
  'Mandarin Chinese',
  'Marathi',
  'Mongolian',
  'Nepali',
  'Norwegian',
  'Odia',
  'Oromo',
  'Pashto',
  'Persian',
  'Polish',
  'Portuguese',
  'Punjabi',
  'Romanian',
  'Russian',
  'Serbian',
  'Shona',
  'Sindhi',
  'Sinhala',
  'Slovak',
  'Slovenian',
  'Somali',
  'Spanish',
  'Sundanese',
  'Swahili',
  'Swedish',
  'Tagalog',
  'Tamil',
  'Telugu',
  'Thai',
  'Turkish',
  'Turkmen',
  'Ukrainian',
  'Urdu',
  'Uzbek',
  'Vietnamese',
  'Xhosa',
  'Yoruba',
  'Zulu',
]);

export const ReplyRequestSchema = z
  .object({
    message: z.string().trim().min(1, 'Message cannot be empty').max(500, 'Message cannot exceed 500 characters'),
    tone: z.enum([
      'Funny',
      'Friendly',
      'Flirty',
      'Confident',
      'Professional',
      'Polite',
      'Supportive',
      'Witty',
      'Rizz',
      'Savage',
      'Unbothered',
      'Opener',
      'Chill',
    ]),
    language: WritingLanguageSchema,
    length: z.enum(['short', 'medium', 'detailed']).default('medium'),
    count: z.number().int().min(1).max(5).default(3),
    challenge_id: z.string().optional(),
  })
  .strict();

export const ReplyOutputSchema = z
  .object({
    suggestions: z.array(z.string()).min(1),
  })
  .strict();

export const CaptionRequestSchema = z
  .object({
    topic: z.string().trim().min(1, 'Topic cannot be empty').max(400, 'Topic cannot exceed 400 characters'),
    platform: z.enum([
      'Instagram',
      'Instagram Reels',
      'Instagram Post',
      'WhatsApp Status',
      'YouTube Shorts',
      'YouTube',
      'TikTok & Shorts',
      'TikTok',
      'Threads & X',
      'General Social Media',
    ]),
    tone: z.enum([
      'Trendy',
      'Witty',
      'Aesthetic',
      'Confident',
      'Professional',
      'Inspirational',
      'Humorous',
      'Savage',
      'Chill',
      'Poetic',
      'Hustle',
      'Minimalist',
    ]),
    language: WritingLanguageSchema,
    length: z.enum(['short', 'medium', 'detailed']).default('medium'),
    include_hooks: z.boolean().default(true),
    include_hashtags: z.boolean().default(true),
    challenge_id: z.string().optional(),
  })
  .strict();

export const CaptionOutputSchema = z
  .object({
    captions: z.array(z.string()).min(1),
    hooks: z.array(z.string()).default([]),
    call_to_actions: z.array(z.string()).default([]),
    hashtags: z.array(z.string()).default([]),
  })
  .strict();

export const BioRequestSchema = z
  .object({
    interests: z.string().trim().min(1, 'Interests cannot be empty').max(300, 'Interests cannot exceed 300 characters'),
    platform: z.enum(['Instagram', 'WhatsApp', 'LinkedIn', 'Twitter/X', 'Dating App', 'General Profile']),
    vibe: z.enum(['Aesthetic', 'Witty', 'Professional', 'Minimalist', 'Minimal', 'Creative', 'Bold']),
    language: WritingLanguageSchema,
    include_usernames: z.boolean().default(true),
  })
  .strict();

export const BioOutputSchema = z
  .object({
    bios: z.array(z.string()).min(1),
    usernames: z.array(z.string()).default([]),
  })
  .strict();

export const VibeCheckRequestSchema = z
  .object({
    text: z.string().trim().min(1, 'Text cannot be empty').max(600, 'Text cannot exceed 600 characters'),
    mode: z
      .enum([
        'roast',
        'polish',
        'dating',
        'work',
        'decoder',
        'excuse',
        'revival',
        'apology',
        'overthinking',
        'flags',
        'story',
        'chemistry',
      ])
      .default('roast'),
    language: WritingLanguageSchema.default('English'),
    challenge_id: z.string().optional(),
  })
  .strict();

export const VibeCheckOutputSchema = z
  .object({
    score: z.number().int().min(0).max(100),
    title: z.string().min(1),
    verdict: z.string().min(1),
    tags: z.array(z.string()).default([]),
    rewrites: z.array(z.string()).min(1),
  })
  .strict();

export const PurchaseVerifySchema = z
  .object({
    product_id: z.enum([
      'vibekit_pro_weekly',
      'vibekit_pro_monthly',
      'vibekit_pro_yearly',
      'vibekit_pro_lifetime',
      'vibekit_lifetime',
      'vibekit_credits_50',
      'credit_pack_50',
      'vibekit_credits_25',
    ]),
    purchase_token: z.string().trim().min(10, 'Invalid purchase token').max(2048),
    order_id: z.string().max(255).optional(),
  })
  .strict();

export const RtdnNotificationSchema = z
  .object({
    message: z.object({
      data: z.string().min(1),
      messageId: z.string().optional(),
      publishTime: z.string().optional(),
    }),
    subscription: z.string().optional(),
  })
  .strict();

export const RewardVerifySchema = z
  .object({
    reward_id: z.string().max(255).optional(),
    ad_network: z.string().max(64).optional(),
    transaction_id: z.string().max(255).optional(),
    nonce: z.string().max(128).optional(),
  })
  .strict();

export const AdMobSsvQuerySchema = z.object({
  ad_network: z.string().optional(),
  ad_unit: z.string().optional(),
  custom_data: z.string().optional(),
  key_id: z.string().min(1),
  reward_amount: z.string().optional(),
  reward_item: z.string().optional(),
  signature: z.string().min(1),
  timestamp: z.string().optional(),
  transaction_id: z.string().min(1),
  user_id: z.string().optional(),
});

export const StreakCheckinSchema = z
  .object({
    utc_offset_minutes: z.number().int().min(-840).max(840).default(0),
    action: z.enum(['generate', 'card_export', 'challenge', 'share', 'save', 'checkin', 'aura_radar']).default('generate'),
  })
  .strict();

export const MilestoneClaimSchema = z
  .object({
    milestone_day: z.union([z.literal(3), z.literal(7), z.literal(14), z.literal(30)]),
  })
  .strict();

export const ReferralClaimSchema = z
  .object({
    referrer_code: z.string().trim().min(4).max(64),
    integrity_token: z.string().max(4096).optional(),
  })
  .strict();

export const FeedbackSchema = z
  .object({
    message: z.string().trim().min(3, 'Feedback message is too short').max(1000, 'Feedback message cannot exceed 1000 characters'),
  })
  .strict();

export type ReplyRequest = z.infer<typeof ReplyRequestSchema>;
export type ReplyOutput = z.infer<typeof ReplyOutputSchema>;
export type CaptionRequest = z.infer<typeof CaptionRequestSchema>;
export type CaptionOutput = z.infer<typeof CaptionOutputSchema>;
export type BioRequest = z.infer<typeof BioRequestSchema>;
export type BioOutput = z.infer<typeof BioOutputSchema>;
export type VibeCheckRequest = z.infer<typeof VibeCheckRequestSchema>;
export type VibeCheckOutput = z.infer<typeof VibeCheckOutputSchema>;
