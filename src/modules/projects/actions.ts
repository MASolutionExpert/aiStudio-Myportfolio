'use server';

import { z } from 'zod';
import { getProjectBySlug } from './repository';
import { ProjectDTO } from './types';

const slugSchema = z
  .string()
  .min(2)
  .max(100)
  .regex(/^[a-z0-9-]+$/, 'Invalid slug format');

export async function fetchCaseStudyBySlug(
  slug: string
): Promise<{ success: boolean; data?: ProjectDTO; error?: string }> {
  const parseResult = slugSchema.safeParse(slug);
  if (!parseResult.success) {
    return { success: false, error: 'Invalid project identifier requested.' };
  }

  const project = await getProjectBySlug(parseResult.data);
  if (!project) {
    return { success: false, error: 'Case study not found or unpublished.' };
  }

  return { success: true, data: project };
}
