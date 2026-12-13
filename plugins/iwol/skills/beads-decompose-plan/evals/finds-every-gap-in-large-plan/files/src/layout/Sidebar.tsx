import { NavLink } from "react-router-dom";

export function Sidebar() {
  return (
    <nav aria-label="Main">
      <NavLink to="/projects">Projects</NavLink>
    </nav>
  );
}
