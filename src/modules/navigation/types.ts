export type NavigationLocation = 'HEADER' | 'FOOTER';

export interface NavigationItemDTO {
  id: string;
  location: NavigationLocation;
  parentId?: string | null;
  label: string;
  href: string;
  order: number;
  visible: boolean;
  isExternal: boolean;
  children?: NavigationItemDTO[];
}
