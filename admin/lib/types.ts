export type Owner = {
  id: string;
  name: string;
  email: string;
  phone: string | null;
  active: boolean;
  createdAt: string;
  _count: { houses: number };
};

/** A one-time credential to hand over (from create or reset-password). */
export type Credential = {
  title: string;
  email: string;
  password: string;
};
