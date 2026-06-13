import { redirect } from "next/navigation";

// Middleware already gates auth; a logged-in user reaching "/" goes to owners.
export default function Home() {
  redirect("/owners");
}
