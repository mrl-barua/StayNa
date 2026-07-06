"use client";

import * as React from "react";
import { motion, useInView, useReducedMotion } from "framer-motion";

interface RevealProps {
  children: React.ReactNode;
  className?: string;
  delay?: number;
  y?: number;
}

/**
 * Gentle fade-and-rise entrance, gated on scroll (in-view) rather than mount.
 *
 * Fail-safe by construction: the server-rendered (and pre-hydration) state is
 * fully visible — no `opacity:0` ever reaches the HTML — so content can never
 * be stuck hidden if JS doesn't run or the IntersectionObserver never fires.
 * Only after hydration are offscreen elements hidden (instantly, while
 * offscreen) and then eased in when scrolled into view. Respects the OS
 * reduced-motion preference.
 */
export function Reveal({ children, className, delay = 0, y = 18 }: RevealProps) {
  const reduce = useReducedMotion();
  const ref = React.useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.15 });
  const [hydrated, setHydrated] = React.useState(false);

  React.useEffect(() => {
    setHydrated(true);
  }, []);

  if (reduce) {
    return <div className={className}>{children}</div>;
  }

  const visible = !hydrated || inView;

  return (
    <motion.div
      ref={ref}
      className={className}
      initial={false}
      animate={visible ? { opacity: 1, y: 0 } : { opacity: 0, y }}
      transition={
        inView ? { duration: 0.7, delay, ease: [0.22, 1, 0.36, 1] } : { duration: 0 }
      }
    >
      {children}
    </motion.div>
  );
}
